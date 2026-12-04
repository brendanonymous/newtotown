import NewToTownCore
import NewToTownSupabase
import SwiftUI

@main
struct NewToTownApp: App {
    @State private var emailVerification = EmailVerificationRouter()
    @State private var onboardingModel: OnboardingModel?
    private let personalInfoService: (any PersonalInfoService)?
    private let makePhotoService: (@Sendable (UUID) -> any PhotoService)?
    private let discoveryService: (any DiscoveryService)?

    private let makeDiscoveryPreferencesService: (@Sendable (UUID) -> any DiscoveryPreferencesService)?
    private let makePlansService: (@Sendable (UUID) -> any PlansService)?
    private let makeMessagingService: (@Sendable (UUID) -> any MessagingService)?

    private let makeContactsService: (@Sendable (UUID) -> any ContactDetailsService)?
    private let makeInterestsService: (@Sendable (UUID) -> any InterestsService)?
    private let makeReportingService: (@Sendable (UUID) -> any ProfileReportingService)?

    init() {
        // Construct the backend once at the app boundary; feature views receive state.
        var services: SupabaseServices?
        let values = Bundle.main.infoDictionary ?? [:]
        if let url = values["SupabaseProjectURL"] as? String,
            let key = values["SupabasePublishableKey"] as? String,
            let configuration = try? SupabaseConfiguration(projectURL: url, publishableKey: key)
        {
            services = SupabaseServices(configuration: configuration)
        }
        _onboardingModel = State(initialValue: services.map { OnboardingModel(service: $0.onboarding) })
        personalInfoService = services?.personalInfo
        discoveryService = services?.discovery
        if let shared = services {
            makePhotoService = { @Sendable (accountID: UUID) -> any PhotoService in
                shared.photos(for: accountID)
            }
            makeContactsService = { @Sendable (accountID: UUID) -> any ContactDetailsService in
                shared.contacts(
                    for: accountID,
                    emailRedirectURL: EmailVerificationCallback.redirectURL(
                        scheme: Bundle.main.bundleIdentifier ?? "com.newtotown.ios"))
            }
            makeInterestsService = { @Sendable (accountID: UUID) -> any InterestsService in
                shared.interests(for: accountID)
            }
            makeReportingService = { @Sendable (accountID: UUID) -> any ProfileReportingService in
                shared.reporting(for: accountID)
            }
            makeDiscoveryPreferencesService = {
                @Sendable (accountID: UUID) -> any DiscoveryPreferencesService in
                shared.discoveryPreferences(for: accountID)
            }
            makePlansService = { shared.plans(for: $0) }
            makeMessagingService = { @Sendable (accountID: UUID) -> any MessagingService in
                shared.messaging(for: accountID)
            }
        } else {
            makePhotoService = nil
            makeContactsService = nil
            makeInterestsService = nil
            makeReportingService = nil
            makePlansService = nil
            makeMessagingService = nil
            makeDiscoveryPreferencesService = nil
        }
    }

    private var activeTheme: BrandTheme {
        BrandTheme(template: .selected(for: onboardingModel?.signupDetails?.gender))
    }

    var body: some Scene {
        WindowGroup {
            // Keep URL-result presentation attached while session routing changes.
            ZStack {
                #if DEBUG
                    if ProcessInfo.processInfo.arguments.contains("--ui-test-discovery-transitions") {
                        DiscoveryTransitionJourneyFixture()
                    } else if ProcessInfo.processInfo.arguments.contains("--ui-test-photo-crop") {
                        PhotoCropJourneyFixture()
                    } else if ProcessInfo.processInfo.arguments.contains("--ui-test-messaging") {
                        MessagingJourneyFixture()
                    } else {
                        productionContent
                    }
                #else
                    productionContent
                #endif
            }
            .tint(activeTheme.primary)
            .environment(\.brandTheme, activeTheme)
            .environment(emailVerification)
            .onOpenURL { url in
                emailVerification.receive(url, scheme: Bundle.main.bundleIdentifier ?? "com.newtotown.ios")
            }
            .sheet(item: $emailVerification.callback) { callback in
                EmailVerificationResultView(
                    callback: callback, accountID: onboardingModel?.accountID,
                    isRestoring: onboardingModel?.step == .loading,
                    makeService: makeContactsService,
                    onVerified: { emailVerification.completedCount += 1 }
                )
                .id(callback.id)
            }
        }
    }

    @ViewBuilder private var productionContent: some View {
        if let onboardingModel {
            AppEntryView(
                model: onboardingModel, personalInfoService: personalInfoService,
                photoService: nil, discoveryService: discoveryService,
                makeMessagingService: makeMessagingService,
                makePlansService: makePlansService,
                makeDiscoveryPreferencesService: makeDiscoveryPreferencesService,
                makeReportingService: makeReportingService, makeInterestsService: makeInterestsService,
                makeContactsService: makeContactsService, makePhotoService: makePhotoService)
        } else {
            NavigationStack { WelcomeView(onJoin: nil) }
        }
    }
}
