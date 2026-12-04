# newtotown

An iPhone app for platonic friendship among men, starting in Scottsdale, Arizona.

## Current build

The app supports email-code signup/sign-in and private profile details. It retains the sage and warm-white welcome screen and pilot overview. Account deletion is available through a confirmation and an authenticated server function; see [deployment and testing](docs/account-deletion.md). Private profile-photo upload is available; camera selfies are conditional on the server-owned [photo-review flag](docs/photo-review-flag.md), which defaults off; see [photo setup and testing](docs/private-photos.md). Opt-in Scottsdale discovery, check/pass decisions, mutual connections, and blocking are available; see [discovery setup and testing](docs/discovery.md). The [messaging backend](docs/messaging.md) is deployed; the iPhone messaging PR adds a Messages tab and text chat for mutual connections, with pull-to-refresh and safe send retries. Manual photo review is not implemented yet. The N remains a temporary typographic mark.

Editable Men/Women branding templates and mutual-connection Plans are implemented in source; see [configuration and rollout](docs/invite-notes-and-branding.md). The new migrations and endpoint are deployed to the isolated test backend; the original backend is unchanged.

See [backend setup and phone journeys](docs/backend-setup.md) before testing live signup. Hosted signup is configured and has passed owner-reported end-to-end testing. The photo, review-flag, discovery migrations, and server functions are deployed for testing; fresh projects still need the documented setup.

## Run

1. Install Xcode 16 or newer (validated locally with Xcode 26.4).
2. Open `NewToTown.xcodeproj`.
3. Select the **NewToTown** scheme and an iPhone simulator, then press Run.

The app targets iOS 17+. No paid membership is needed for simulator use. Public backend settings are included; live signup also needs the documented Supabase setup.

For a physical iPhone, copy `Configuration/Local.xcconfig.example` to `Configuration/Local.xcconfig`, enter your Team ID and an available bundle identifier, then select the connected phone in Xcode. Local configuration is ignored by Git. For TestFlight distribution, follow the [archive, upload, and tester setup](docs/testflight.md). An active Apple Developer membership is required. The repository already includes the current app icon.

## Check

```sh
swift test
xcodebuild -project NewToTown.xcodeproj -scheme NewToTown \
  -configuration Debug -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath DerivedData CODE_SIGNING_ALLOWED=NO build
```

Swift Package tests validate configuration, profile rules, and onboarding transitions using a test service that sends no email. The Xcode build validates the iPhone UI. CI also runs the signup-entry UI test on an iPhone simulator and PostgreSQL access-policy tests. No production credentials are required.

## Code map

- `App/`: app entry point, shared design tokens, and feature screens.
- `Sources/NewToTownCore/`: profile rules, onboarding state, and service interfaces without a backend dependency.
- `Sources/NewToTownSupabase/`: Supabase integration and public connection configuration. Created by the app entry point, not feature views.
- `Tests/`: core behavior tests.
- `Configuration/`: shared build settings and a local signing example.
- `docs/`: architecture and implementation scope.

See [architecture](docs/architecture.md) and [delivery plan](docs/delivery-plan.md).

For a separate backend and app installation, select the [NewToTown Test scheme](docs/test-environment.md). The [demo seed tool](scripts/seed-demo/README.md) prepares fifty fictional profiles for that isolated project. The [interests backend](docs/interests.md) is available there; its iPhone editing controls are a separate implementation step.

First-time onboarding and persistent agreement behavior: [onboarding agreement](docs/onboarding-agreement.md).

Private contact details in Settings: [Personal info](docs/personal-info.md).

Approved messaging design: [schema proposal](docs/messaging-schema-proposal.md). Code organization assessment: [structure review](docs/code-structure-review.md).
