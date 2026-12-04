import NewToTownCore
import SwiftUI

/// Session routing lives at the window root, rather than inside a signup sheet.
struct AppEntryView: View {
    @Bindable var model: OnboardingModel
    let personalInfoService: (any PersonalInfoService)?
    let photoService: (any PhotoService)?
    let discoveryService: (any DiscoveryService)?
    let makeMessagingService: (@Sendable (UUID) -> any MessagingService)?
    var makePlansService: (@Sendable (UUID) -> any PlansService)? = nil
    var makeDiscoveryPreferencesService: (@Sendable (UUID) -> any DiscoveryPreferencesService)? = nil
    var makeReportingService: (@Sendable (UUID) -> any ProfileReportingService)? = nil
    var makeInterestsService: (@Sendable (UUID) -> any InterestsService)? = nil
    var makeContactsService: (@Sendable (UUID) -> any ContactDetailsService)? = nil
    var makePhotoService: (@Sendable (UUID) -> any PhotoService)? = nil
    @State private var showsSignup = false

    var body: some View {
        Group {
            if model.step == .saved, let accountID = model.accountID {
                SignedInView(
                    account: model, accountID: accountID, personalInfoService: personalInfoService,
                    photoService: makePhotoService?(accountID) ?? photoService,
                    discoveryService: discoveryService,
                    messagingService: makeMessagingService?(accountID),
                    plansService: makePlansService?(accountID),
                    preferencesService: makeDiscoveryPreferencesService?(accountID),
                    reportingService: makeReportingService?(accountID),
                    interestsService: makeInterestsService?(accountID),
                    contactsService: makeContactsService?(accountID)
                )
                .id(accountID)
            } else if showsSignup || model.isSignedIn || model.step == .loading
                || model.step == .restoreFailed
            {
                OnboardingView(
                    model: model,
                    interestsService: model.accountID.flatMap { makeInterestsService?($0) }
                ) {
                    model.restartSignIn()
                    showsSignup = false
                }
            } else {
                NavigationStack {
                    WelcomeView {
                        model.restartSignIn()
                        showsSignup = true
                    }
                }
            }
        }
        .onChange(of: model.step) { old, new in
            if new == .signIn && [.saved, .profile, .interests, .eligibility, .introduction, .restoreFailed].contains(old) {
                showsSignup = false
            }
        }
        .task { await model.restore() }
    }
}
