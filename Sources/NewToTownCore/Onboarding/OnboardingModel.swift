import Foundation
import Observation

@MainActor
@Observable
public final class OnboardingModel {
    public enum Step: Equatable {
        case loading, signIn, code, eligibility, introduction, profile, interests, saved, restoreFailed
    }

    public private(set) var step: Step = .loading
    public private(set) var isBusy = false
    public private(set) var errorMessage: String?
    public private(set) var signInIdentifier: SignInIdentifier?
    public private(set) var resendAvailableAt = Date.distantPast
    public var draft = ProfileDraft()
    public private(set) var signupDetails: SignupDetails?

    private let service: any OnboardingService
    private var userID: UUID?
    private var hasAcceptedAgreement = false

    public var accountID: UUID? { userID }
    public var isSignedIn: Bool { userID != nil }
    public var canDeleteAccount: Bool { isSignedIn }

    public init(service: any OnboardingService) { self.service = service }

    public func restore() async {
        guard !isBusy else { return }
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        do {
            guard let id = try await service.currentUserID() else {
                clearAccount()
                return
            }
            userID = id
            try await loadProfile(for: id)
        } catch {
            step = .restoreFailed
            errorMessage = "We couldn’t load your account. Check your connection and try again."
        }
    }

    public func requestCode(email input: String) async {
        guard !isBusy else { return }
        let normalized = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard normalized.range(of: #"^[^\s@]+@[^\s@]+\.[^\s@]+$"#, options: .regularExpression) != nil else {
            errorMessage = "Enter a valid email address."
            return
        }
        await requestCode(to: .email(normalized))
    }

    public func requestCode(phone input: String) async {
        guard !isBusy else { return }
        guard let number = PhoneNumber(rawValue: input) else {
            errorMessage = "Enter a valid phone number, including the country code outside the US."
            return
        }
        await requestCode(to: .phone(number))
    }

    private func requestCode(to identifier: SignInIdentifier) async {
        guard !isBusy else { return }
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        do {
            try await service.sendCode(to: identifier)
            signInIdentifier = identifier
            resendAvailableAt = Date.now.addingTimeInterval(60)
            step = .code
        } catch {
            errorMessage =
                "We couldn’t send a code. Check your connection or wait a minute before trying again."
        }
    }

    public func resendCode() async {
        guard step == .code, Date.now >= resendAvailableAt, let signInIdentifier else { return }
        await requestCode(to: signInIdentifier)
    }

    public func restartSignIn() {
        guard !isBusy else { return }
        step = .signIn
        signInIdentifier = nil
        errorMessage = nil
    }

    public func verify(code: String) async {
        guard !isBusy, step == .code, let signInIdentifier else { return }
        let code = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (6...10).contains(code.count), code.allSatisfy({ $0.isASCII && $0.isNumber }) else {
            errorMessage =
                signInIdentifier.isPhone
                ? "Enter the numeric code from your text message."
                : "Enter the numeric code from your email."
            return
        }
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        do {
            let id = try await service.verifyCode(code, identifier: signInIdentifier)
            userID = id
            do {
                try await loadProfile(for: id)
            } catch {
                step = .restoreFailed
                errorMessage = "You’re signed in, but we couldn’t load your profile. Try again."
            }
        } catch {
            errorMessage = "That code couldn’t be verified. Check it or request a new one."
        }
    }

    public func saveProfile() async {
        guard !isBusy, step == .profile, hasAcceptedAgreement, let userID else { return }
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        do {
            let profile = try Profile(id: userID, draft: draft)
            try await service.save(profile)
            draft = ProfileDraft(profile: profile)
            step = .interests
        } catch let error as ProfileValidationError {
            errorMessage = error.localizedDescription
        } catch {
            errorMessage = "Your profile wasn’t saved. Check your connection and try again."
        }
    }

    /// Interests are optional. Only a newly saved profile enters this prompt;
    /// restored accounts continue directly to their signed-in home.
    public func finishInterestPrompt() {
        guard !isBusy, step == .interests, userID != nil else { return }
        step = .saved
    }

    /// Eligibility is recorded before introduction slides and independently of the profile.
    public func completeEligibility(isAdult: Bool, gender: AccountGender?, city: String) async {
        guard !isBusy, step == .eligibility, let userID else { return }
        guard isAdult else {
            errorMessage = "You must be 18 or older to join newtotown."
            return
        }
        guard let gender else {
            errorMessage = "Please select male or female."
            return
        }
        guard city == SignupDetails.pilotCity else {
            errorMessage = "We’re only welcoming members in Scottsdale right now."
            return
        }
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        do {
            try await service.saveSignupDetails(SignupDetails(userID: userID, gender: gender))
            // Read the authoritative first write, including after a lost-response retry.
            try await loadProfile(for: userID)
        } catch {
            errorMessage = "We couldn’t save your signup details. Please try again."
        }
    }

    public func acceptIntroduction() async {
        guard !isBusy, step == .introduction, let userID else { return }
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        do {
            try await service.acceptAgreement(for: userID)
            hasAcceptedAgreement = true
            try await loadProfile(for: userID)
        } catch {
            errorMessage = "We couldn’t finish setting up your account. Try again."
        }
    }

    /// Update an existing profile without routing the signed-in shell back to signup.
    /// The editor supplies a separate draft; publish it only after a successful save.
    public func updateProfile(_ candidate: ProfileDraft) async throws {
        guard !isBusy, step == .saved, hasAcceptedAgreement, let userID else {
            throw ProfileUpdateError.unavailable
        }
        try Task.checkCancellation()
        let profile = try Profile(id: userID, draft: candidate)
        isBusy = true
        defer { isBusy = false }
        try await service.save(profile)
        try Task.checkCancellation()
        guard self.userID == userID, step == .saved else { throw ProfileUpdateError.unavailable }
        draft = ProfileDraft(profile: profile)
    }

    public func signOut() async {
        guard !isBusy else { return }
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        do {
            try await service.signOut()
            clearAccount()
        } catch {
            errorMessage = "Sign out failed. Please try again."
        }
    }

    public func deleteAccount() async {
        guard !isBusy, userID != nil else { return }
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }
        do {
            try await service.deleteAccount()
            clearAccount()
        } catch {
            errorMessage =
                "We couldn’t confirm account deletion. Try again, or sign out and sign in to check your account."
        }
    }

    private func clearAccount() {
        userID = nil
        hasAcceptedAgreement = false
        signupDetails = nil
        draft = ProfileDraft()
        signInIdentifier = nil
        resendAvailableAt = .distantPast
        step = .signIn
    }

    private func loadProfile(for id: UUID) async throws {
        signupDetails = try await service.signupDetails(for: id)
        guard signupDetails != nil else {
            step = .eligibility
            return
        }
        hasAcceptedAgreement = try await service.hasAcceptedAgreement(for: id)
        guard hasAcceptedAgreement else {
            step = .introduction
            return
        }
        if let profile = try await service.profile(for: id) {
            draft = ProfileDraft(profile: profile)
            step = .saved
        } else {
            draft = ProfileDraft()
            draft.platonicAgreement = true
            step = .profile
        }
    }
}

public enum ProfileUpdateError: Error, Equatable, Sendable { case unavailable }
