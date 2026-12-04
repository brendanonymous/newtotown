import Foundation
import Testing

@testable import NewToTownCore

@MainActor
private final class TestOnboardingService: OnboardingService {
    enum Failure: Error { case unavailable }
    let id = UUID()
    var details: SignupDetails?
    var failDetailsSave = false
    var detailSaves = 0
    init() { details = SignupDetails(userID: id, gender: .male) }
    func signupDetails(for userID: UUID) throws -> SignupDetails? {
        if failLoad { throw Failure.unavailable }
        return details
    }
    func saveSignupDetails(_ details: SignupDetails) throws {
        if failDetailsSave { throw Failure.unavailable }
        if self.details == nil { self.details = details }
        detailSaves += 1
    }
    var signedIn = false
    var acceptedAgreement = true
    var failAcceptance = false
    var acceptances = 0
    var storedProfile: Profile?
    var sentIdentifiers: [SignInIdentifier] = []
    var failSend = false
    var failVerify = false
    var failLoad = false
    var failSave = false
    var saves = 0
    var onSave: (@MainActor (Profile) async throws -> Void)?
    var failDelete = false
    var deletions = 0

    func currentUserID() async throws -> UUID? { signedIn ? id : nil }
    func sendCode(to identifier: SignInIdentifier) async throws {
        if failSend { throw Failure.unavailable }
        sentIdentifiers.append(identifier)
    }
    func verifyCode(_ code: String, identifier: SignInIdentifier) async throws -> UUID {
        if failVerify { throw Failure.unavailable }
        signedIn = true
        return id
    }
    func profile(for userID: UUID) async throws -> Profile? {
        if failLoad { throw Failure.unavailable }
        return storedProfile
    }
    func hasAcceptedAgreement(for userID: UUID) async throws -> Bool {
        if failLoad { throw Failure.unavailable }
        return acceptedAgreement
    }
    func acceptAgreement(for userID: UUID) async throws {
        if failAcceptance { throw Failure.unavailable }
        acceptedAgreement = true
        acceptances += 1
    }
    func save(_ profile: Profile) async throws {
        if let onSave { try await onSave(profile) }
        if failSave { throw Failure.unavailable }
        saves += 1
        storedProfile = profile
    }
    func deleteAccount() async throws {
        if failDelete { throw Failure.unavailable }
        deletions += 1
        signedIn = false
        storedProfile = nil
        acceptedAgreement = false
    }
    func signOut() async throws { signedIn = false }
}

@Test @MainActor func completesSignupAndRestoresSavedProfile() async {
    let service = TestOnboardingService()
    let model = OnboardingModel(service: service)
    await model.restore()
    #expect(model.step == .signIn)
    #expect(!model.isSignedIn)
    await model.requestCode(email: "  ALEX@example.com ")
    #expect(service.sentIdentifiers == [.email("alex@example.com")])
    #expect(model.step == .code)
    await model.verify(code: "123456")
    #expect(model.step == .profile)
    #expect(model.isSignedIn)
    model.draft = validDraft()
    await model.saveProfile()
    #expect(model.step == .interests)
    model.finishInterestPrompt()
    #expect(model.step == .saved)
    #expect(service.storedProfile?.id == service.id)
    let restored = OnboardingModel(service: service)
    await restored.restore()
    #expect(restored.step == .saved)
    #expect(restored.draft.firstName == "Alex")
    await restored.signOut()
    #expect(restored.step == .signIn)
    #expect(!restored.isSignedIn)
    #expect(restored.draft == ProfileDraft())
}

@Test @MainActor func invalidEmailAndFailedDeliveryDoNotAdvance() async {
    let service = TestOnboardingService()
    let model = OnboardingModel(service: service)
    await model.restore()
    await model.requestCode(email: "invalid")
    #expect(service.sentIdentifiers.isEmpty)
    service.failSend = true
    await model.requestCode(email: "alex@example.com")
    #expect(model.step == .signIn)
    #expect(model.errorMessage != nil)
    #expect(!model.isBusy)
}

@Test @MainActor func failedVerificationStaysOnCodeStep() async {
    let service = TestOnboardingService()
    let model = OnboardingModel(service: service)
    await model.requestCode(email: "alex@example.com")
    service.failVerify = true
    await model.verify(code: "123456")
    #expect(model.step == .code)
    #expect(!service.signedIn)
    await model.resendCode()
    #expect(service.sentIdentifiers.count == 1)
}

@Test @MainActor func loadFailureDoesNotOverwriteExistingProfile() async {
    let service = TestOnboardingService()
    service.signedIn = true
    service.failLoad = true
    let model = OnboardingModel(service: service)
    await model.restore()
    #expect(model.step == .restoreFailed)
    #expect(service.saves == 0)
    service.failLoad = false
    await model.restore()
    #expect(model.step == .profile)
}

@Test @MainActor func invalidAndFailedSavesPreserveDraft() async {
    let service = TestOnboardingService()
    service.signedIn = true
    let model = OnboardingModel(service: service)
    await model.restore()
    await model.saveProfile()
    #expect(service.saves == 0)
    model.draft = validDraft()
    service.failSave = true
    await model.saveProfile()
    #expect(model.step == .profile)
    #expect(model.draft == validDraft())
    #expect(model.errorMessage != nil)
}

@Test @MainActor func deletionClearsPrivateStateAndAllowsNewSignup() async throws {
    let service = TestOnboardingService()
    service.signedIn = true
    service.storedProfile = try Profile(id: service.id, draft: validDraft())
    let model = OnboardingModel(service: service)
    await model.restore()
    await model.deleteAccount()
    #expect(service.deletions == 1)
    #expect(!model.isSignedIn)
    #expect(!service.signedIn)
    #expect(service.storedProfile == nil)
    #expect(model.step == .signIn)
    #expect(model.draft == ProfileDraft())
    #expect(model.signInIdentifier == nil)
    #expect(model.resendAvailableAt == .distantPast)
    #expect(model.errorMessage == nil)
    #expect(!model.isBusy)
    await model.deleteAccount()
    #expect(service.deletions == 1)
    await model.requestCode(email: "new@example.com")
    #expect(model.step == .code)
}

@Test @MainActor func failedDeletionKeepsProfileAndCanBeRetried() async throws {
    let service = TestOnboardingService()
    service.signedIn = true
    service.storedProfile = try Profile(id: service.id, draft: validDraft())
    let model = OnboardingModel(service: service)
    await model.restore()
    let originalDraft = model.draft
    service.failDelete = true
    await model.deleteAccount()
    #expect(model.step == .saved)
    #expect(model.draft == originalDraft)
    #expect(model.errorMessage != nil)
    #expect(!model.isBusy)
    #expect(service.deletions == 0)
    service.failDelete = false
    await model.deleteAccount()
    #expect(model.step == .signIn)
    #expect(service.deletions == 1)
}

@Test @MainActor func firstSignupRequiresPersistedAgreementBeforeProfileAndNeverRepeatsIt() async throws {
    let service = TestOnboardingService()
    service.acceptedAgreement = false
    let model = OnboardingModel(service: service)
    await model.requestCode(email: "alex@example.com")
    await model.verify(code: "123456")
    #expect(model.step == .introduction)
    model.draft = validDraft()
    await model.saveProfile()
    #expect(service.saves == 0)
    service.failAcceptance = true
    await model.acceptIntroduction()
    #expect(model.step == .introduction)
    #expect(model.errorMessage != nil)
    service.failAcceptance = false
    await model.acceptIntroduction()
    #expect(model.step == .profile)
    #expect(model.draft.platonicAgreement)
    #expect(service.acceptances == 1)
    // Resume an accepted signup even if no profile was saved yet.
    let resumed = OnboardingModel(service: service)
    await resumed.restore()
    #expect(resumed.step == .profile)
    #expect(service.acceptances == 1)
    resumed.draft = validDraft()
    await resumed.saveProfile()
    #expect(resumed.step == .interests)
    resumed.finishInterestPrompt()
    try await resumed.updateProfile(resumed.draft)
    #expect(resumed.step == .saved)
    await resumed.signOut()
    await resumed.requestCode(email: "alex@example.com")
    await resumed.verify(code: "123456")
    #expect(resumed.step == .saved)
    #expect(service.acceptances == 1)
}

@Test @MainActor func pendingIntroductionSurvivesRestartWithoutInventingConsent() async {
    let service = TestOnboardingService()
    service.signedIn = true
    service.acceptedAgreement = false
    let model = OnboardingModel(service: service)
    await model.restore()
    #expect(model.step == .introduction)
    #expect(service.acceptances == 0)
    await model.signOut()
    #expect(model.step == .signIn)
}

@Test @MainActor func existingPilotAccountAcceptsOnceWithoutChangingSavedProfile() async throws {
    let service = TestOnboardingService()
    service.signedIn = true
    service.acceptedAgreement = false
    service.storedProfile = try Profile(id: service.id, draft: validDraft())
    let original = service.storedProfile
    let model = OnboardingModel(service: service)
    await model.restore()
    #expect(model.step == .introduction)
    await model.acceptIntroduction()
    #expect(model.step == .saved)
    #expect(service.storedProfile == original)
    #expect(service.saves == 0)
    await model.restore()
    #expect(model.step == .saved)
    #expect(service.acceptances == 1)
}

@Test @MainActor func missingSessionClearsPreviousAccountAndDraftBeforeReturningToEmail() async throws {
    let service = TestOnboardingService()
    service.signedIn = true
    service.storedProfile = try Profile(id: service.id, draft: validDraft())
    let model = OnboardingModel(service: service)
    await model.restore()
    #expect(model.isSignedIn)
    #expect(model.step == .saved)
    // The session may disappear between a failed restore and its retry.
    service.signedIn = false
    await model.restore()
    #expect(model.step == .signIn)
    #expect(!model.isSignedIn)
    #expect(!model.canDeleteAccount)
    #expect(model.draft == ProfileDraft())
    await #expect(throws: ProfileUpdateError.unavailable) { try await model.updateProfile(validDraft()) }
    #expect(model.step == .signIn)
}

@Test @MainActor func phoneSignupUsesOneVerifiedIdentifierAndKeepsAgreementFlow() async throws {
    let service = TestOnboardingService()
    service.acceptedAgreement = false
    let model = OnboardingModel(service: service)
    await model.restore()
    await model.requestCode(phone: "(480) 555-0142")
    let number = try #require(PhoneNumber(rawValue: "+14805550142"))
    #expect(service.sentIdentifiers == [.phone(number)])
    #expect(model.signInIdentifier == .phone(number) && model.step == .code)
    await model.resendCode()
    #expect(service.sentIdentifiers.count == 1)
    await model.verify(code: "abc")
    #expect(!model.isSignedIn && model.errorMessage?.contains("text message") == true)
    await model.verify(code: "123456")
    #expect(model.step == .introduction && model.isSignedIn)
    await model.acceptIntroduction()
    #expect(model.step == .profile)
    await model.signOut()
    #expect(model.signInIdentifier == nil && model.step == .signIn)
}

@Test @MainActor func invalidPhoneAndSwitchingMethodsNeverVerifyOldIdentifier() async {
    let service = TestOnboardingService()
    let model = OnboardingModel(service: service)
    await model.restore()
    await model.requestCode(phone: "480")
    #expect(service.sentIdentifiers.isEmpty && model.step == .signIn)
    await model.requestCode(email: "alex@example.com")
    model.restartSignIn()
    #expect(model.signInIdentifier == nil)
    await model.verify(code: "123456")
    #expect(!model.isSignedIn && model.step == .signIn)
    service.failSend = true
    await model.requestCode(phone: "4805550142")
    #expect(model.signInIdentifier == nil && model.step == .signIn)
}

@Test @MainActor func updatingSavedProfileKeepsShellAndCommitsOnlyAfterSuccess() async throws {
    let service = TestOnboardingService()
    service.signedIn = true
    service.storedProfile = try Profile(id: service.id, draft: validDraft())
    let model = OnboardingModel(service: service)
    await model.restore()
    let previous = model.draft
    var edited = previous
    edited.firstName = "  Taylor  "
    #expect(model.draft == previous)
    service.failSave = true
    await #expect(throws: TestOnboardingService.Failure.unavailable) {
        try await model.updateProfile(edited)
    }
    #expect(model.draft == previous && model.step == .saved && !model.isBusy)
    service.failSave = false
    try await model.updateProfile(edited)
    #expect(model.draft.firstName == "Taylor" && model.step == .saved)
    #expect(service.storedProfile?.firstName == "Taylor")
    #expect(service.acceptances == 0)
}

@Test @MainActor func invalidProfileEditNeverWritesOrChangesSavedDetails() async throws {
    let service = TestOnboardingService()
    service.signedIn = true
    service.storedProfile = try Profile(id: service.id, draft: validDraft())
    let model = OnboardingModel(service: service)
    await model.restore()
    let previous = model.draft
    var edited = previous
    edited.firstName = ""
    await #expect(throws: ProfileValidationError.self) { try await model.updateProfile(edited) }
    #expect(service.saves == 0 && model.draft == previous && model.step == .saved)
}

@Test @MainActor func cancelledProfileEditDoesNotPublishLateSaveAsSuccess() async throws {
    let service = TestOnboardingService()
    service.signedIn = true
    service.storedProfile = try Profile(id: service.id, draft: validDraft())
    let model = OnboardingModel(service: service)
    await model.restore()
    let previous = model.draft
    var edited = previous
    edited.firstName = "Taylor"
    let started = AsyncStream<Void>.makeStream()
    var events = started.stream.makeAsyncIterator()
    var pending: CheckedContinuation<Void, any Error>?
    service.onSave = { _ in
        try await withCheckedThrowingContinuation {
            pending = $0
            started.continuation.yield(())
        }
    }
    let update = Task { try await model.updateProfile(edited) }
    await events.next()
    #expect(model.isBusy && model.step == .saved && model.draft == previous)
    await #expect(throws: ProfileUpdateError.unavailable) { try await model.updateProfile(previous) }
    update.cancel()
    pending?.resume()
    await #expect(throws: CancellationError.self) { try await update.value }
    #expect(model.draft == previous && model.step == .saved && !model.isBusy)
    started.continuation.finish()
}

@Test @MainActor func interestPromptOnlyFollowsSuccessfulNewProfileSave() async throws {
    let service = TestOnboardingService()
    service.signedIn = true
    let model = OnboardingModel(service: service)
    model.finishInterestPrompt()
    #expect(model.step == .loading)
    await model.restore()
    model.finishInterestPrompt()
    #expect(model.step == .profile)
    model.draft = validDraft()
    service.failSave = true
    await model.saveProfile()
    #expect(model.step == .profile)
    service.failSave = false
    await model.saveProfile()
    #expect(model.step == .interests && service.saves == 1)
    await #expect(throws: ProfileUpdateError.unavailable) { try await model.updateProfile(validDraft()) }
    // A restored saved account is not forced through optional setup again.
    let restored = OnboardingModel(service: service)
    await restored.restore()
    #expect(restored.step == .saved)
    model.finishInterestPrompt()
    #expect(model.step == .saved && service.saves == 1)
    await model.signOut()
    model.finishInterestPrompt()
    #expect(model.step == .signIn && !model.isSignedIn)
}

@Test @MainActor func signupAnswersPersistBeforeSlidesAndRestoreAcrossLogins() async throws {
    let service = TestOnboardingService()
    service.signedIn = true
    service.acceptedAgreement = false
    service.details = nil
    let model = OnboardingModel(service: service)
    await model.restore()
    #expect(model.step == .eligibility && model.signupDetails == nil)
    await model.acceptIntroduction()
    #expect(service.acceptances == 0)
    await model.completeEligibility(isAdult: true, gender: .female, city: "Scottsdale")
    #expect(model.step == .introduction && model.signupDetails?.gender == .female)
    #expect(service.detailSaves == 1 && service.saves == 0 && service.acceptances == 0)
    // Even an incomplete signup restores the saved palette before its slides.
    let resumed = OnboardingModel(service: service)
    await resumed.restore()
    #expect(resumed.step == .introduction && resumed.signupDetails?.gender == .female)
    await resumed.acceptIntroduction()
    #expect(resumed.step == .profile && resumed.signupDetails?.gender == .female)
    resumed.draft = validDraft()
    await resumed.saveProfile()
    resumed.finishInterestPrompt()
    var edited = resumed.draft
    edited.firstName = "Jamie"
    try await resumed.updateProfile(edited)
    #expect(resumed.signupDetails?.gender == .female)
    await resumed.signOut()
    #expect(resumed.signupDetails == nil)
    await resumed.requestCode(phone: "4805550142")
    await resumed.verify(code: "123456")
    #expect(resumed.step == .saved && resumed.signupDetails?.gender == .female)
    #expect(service.detailSaves == 1)
}

@Test @MainActor func eligibilityRejectsUnderageMissingGenderAndOutsidePilotWithoutWriting() async {
    let service = TestOnboardingService()
    service.signedIn = true
    service.details = nil
    let model = OnboardingModel(service: service)
    await model.restore()
    for (adult, gender, city) in [(false, AccountGender?.some(.female), "Scottsdale"),
                                   (true, nil, "Scottsdale"), (true, .some(.male), "Phoenix")] {
        await model.completeEligibility(isAdult: adult, gender: gender, city: city)
        #expect(model.step == .eligibility && model.errorMessage != nil)
        #expect(model.signupDetails == nil && service.detailSaves == 0)
    }
    service.failDetailsSave = true
    await model.completeEligibility(isAdult: true, gender: .female, city: "Scottsdale")
    #expect(model.step == .eligibility && model.signupDetails == nil && model.errorMessage != nil)
    service.failDetailsSave = false
    await model.completeEligibility(isAdult: true, gender: .male, city: "Scottsdale")
    #expect(model.signupDetails?.gender == .male)
}

@Test @MainActor func existingAccountRecordsAnswersOnceWithoutReplayingAcceptedSlides() async throws {
    let service = TestOnboardingService()
    service.signedIn = true
    service.details = nil
    service.storedProfile = try Profile(id: service.id, draft: validDraft())
    let model = OnboardingModel(service: service)
    await model.restore()
    #expect(model.step == .eligibility)
    await model.completeEligibility(isAdult: true, gender: .female, city: "Scottsdale")
    #expect(model.step == .saved && service.saves == 0)
    await model.completeEligibility(isAdult: true, gender: .male, city: "Scottsdale")
    #expect(model.signupDetails?.gender == .female && service.detailSaves == 1)
}

@Test @MainActor func signupRetryUsesFirstSavedAnswersAfterLostResponse() async {
    let service = TestOnboardingService()
    service.signedIn = true
    service.details = nil
    let model = OnboardingModel(service: service)
    await model.restore()
    // Another device completed intake while this one was showing its form.
    service.details = SignupDetails(userID: service.id, gender: .female)
    await model.completeEligibility(isAdult: true, gender: .male, city: "Scottsdale")
    #expect(model.signupDetails?.gender == .female)
}
