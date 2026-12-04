# Architecture

## Boundaries

Use native SwiftUI for this iPhone-only pilot. Group screens and their state by feature under `App/Features`. Put shared colors and reusable visual elements in `App/DesignSystem` only when they are shared. `ProfileCard` shares photo layout and public-field icons between the owner, discovery, and connections.

`NewToTownCore` contains profile rules, onboarding/photo/discovery models, typed photo requirements, and service interfaces. It has no SwiftUI or Supabase dependency. `NewToTownSupabase` depends on the core and the official SDK; it contains the concrete service and public connection configuration. Configuration tests reject malformed endpoints and privileged-key formats, but server authorization still relies on RLS.

`NewToTownApp` reads configuration and owns the onboarding model. `AppEntryView` restores the session and routes welcome/signup/saved-account screens at the window root; the signed-in app is not presented inside a signup sheet. Views receive that model instead of creating backend clients. The welcome preview supplies only a navigation callback and makes no backend connection. The dependency direction is `App → NewToTownSupabase → NewToTownCore`, with views also importing the core directly. Feature screens own transient photo/discovery/messaging state. Private contact information has its own `Account` core model/service and Supabase adapter; [Personal info](personal-info.md) shows private contacts and verifies missing contact additions on the current account. Saved accounts render `SignedInView` with native Discovery/Connections/Messages/Profile navigation stacks; Settings and Preferences open from Profile. `ProfileHomeView` renders the owner profile and presents the editor menu. The menu's Photos, About Me, and Interests sections push on its navigation stack; the empty-photo shortcut pushes directly from the profile. `EditorPage` supports pushed or standalone editors, while `EditorExitGuard` shares Back/Close, busy-state, and unsaved-photo protection with `EditorSheet`; `ProfileEditorView` edits a local draft and saves through `OnboardingModel.updateProfile` without changing the saved-account routing state. The shell owns account-action presentation, while the onboarding/account model retains sign-out/deletion state transitions.

Supabase calls live in the account, onboarding, photo, and discovery services, behind their core interfaces. `SupabaseServices` shares one client/session between them. `OnboardingModel` owns transitions, loading, and retryable errors; SwiftUI views render it. Views do not construct database queries. `FirstSignupIntroduction` presents the one-time slides; `OnboardingModel` advances only after the account-level acceptance is persisted. See [onboarding agreement](onboarding-agreement.md). Add abstractions when a real integration or test requires them; avoid speculative base classes and generic repository layers.

## Configuration and data

The app embeds public connection values through build configuration. It uses the pinned official Supabase Swift SDK for phone/email OTP, Keychain session persistence, refresh, and profile queries. The SQL migration and policy tests are versioned under `supabase/`. Hosted schema changes are not applied automatically.

Only the project URL and publishable key may ship in the client. Database passwords, secret keys, and service-role keys must never enter the app bundle, Git, or logs. RLS policies and storage policies are mandatory before exposing user data.

Selfies use owner-only private storage. The server-owned [photo-review flag](photo-review-flag.md) controls collection and eligibility requirements; reviewer authorization remains separate work. A client-controlled flag must never grant reviewer access or approve a profile. Define retention, deletion, and consent before collecting selfies. Manual photo review does not verify legal identity, age, or background.

Discovery uses a separate authenticated Edge Function for public profile projection and short-lived profile-photo links. It shares photo-review eligibility with the flag feature and keeps private profile rows and selfies behind their existing owner policies; see [discovery](discovery.md).

## UI

The supplied reference informs the palette, spacing, and restrained typography. It is a visual reference, not executable requirements. Text uses semantic font styles and scrollable layouts for Dynamic Type. Shared brand colors and logo assets adapt to light and dark appearance; the app follows the device appearance.

## Review

Keep PRs focused and document user-visible behavior, validation, and limitations. Test decisions and permission boundaries when implemented. Do not add snapshot tests that simply duplicate static layout. Never merge without owner review.

## Directory map

- `App/Features/<feature>`: SwiftUI screens and platform bridges.
- `App/DesignSystem` and `App/Assets.xcassets`: shared visual components and artwork.
- `Sources/NewToTownCore/<feature>`: platform-independent rules, state models, and service contracts.
- `Sources/NewToTownSupabase/<feature>`: SDK adapters; shared configuration/client construction stays at the package root.
- `Tests/<module>/<feature>` and `UITests`: core/integration-boundary tests and iPhone UI journeys.
- `supabase/functions`, `supabase/migrations`, and `supabase/tests`: server handlers, versioned schema, and policy checks.
- `Configuration`, `scripts`, and `docs`: build settings, asset tooling, and operational documentation.

A missing session clears the account ID, draft, and agreement state before returning to login. Discovery refreshes wait for an in-flight request to finish cancellation rather than dropping the new tab's refresh. Regression tests cover both lifecycle rules.

The [October 17 code structure review](code-structure-review.md) records the current boundaries, growth risks, and planned messaging placement. The [messaging schema](messaging-schema-proposal.md) is approved. The [messaging backend](messaging.md) adds private tables and a separate endpoint with command/projection modules; `_shared` contains Auth/HTTP and profile-photo primitives used by multiple server features. The iPhone messaging PR adds the Core service/state models, account-bound SDK adapter, conversation screens, and signed-in composition extraction. Account-keyed shell identity and state-generation checks reject late responses after leaving an account; SDK request ownership is checked before sending and after receiving. See [messaging](messaging.md) for refresh/retry behavior and device acceptance.

Connection reporting has its own Moderation feature across App, Core, and Supabase. It uses the existing account-bound Functions transport and shared Auth/HTTP helpers, rather than adding moderation commands to discovery or duplicating SDK clients. Review status and report records remain server-only; the app receives a receipt ID.

Phone signup uses a typed `SignInIdentifier` and a small `SignInEntryView`, keeping delivery-channel selection out of profile rules. Existing email login remains available; see [phone sign-in](phone-sign-in.md) for provider setup and account-migration limits.

Profile interests and Discovery filters have a dedicated `Interests` feature in App, Core, and Supabase. The catalog comes from the server; selection limits, validation, and save state live in Core. Shared profile cards render safe public tags. See [interests](interests.md) for matching behavior and deployment. Contact additions stay within the existing `Account` feature and use owner-bound Auth transport; neither feature introduces a generic repository layer or a second shared SDK client.

## Maintaining the structure

Keep feature screens, Core behavior and Supabase adapters in their corresponding feature folders. Match behavioral test folders to the features they exercise.

- Views own transient input and presentation; models own workflow decisions, loading, errors, and service calls. Keep main-thread UI state explicit with `@MainActor`.
- Core types and interfaces must not import SwiftUI or Supabase. Backend services return app models rather than SDK response types.
- Construct dependencies at the app boundary. When a second backend service is introduced, share one configured Supabase client/session across services rather than creating independent clients in each feature.
- Keep profile data private. Discovery needs its own limited projection and read model; never reuse the private profile payload containing birthday as a public card.
- Extract a view or service when it gains a distinct responsibility or is reused. Avoid generic base models, repository frameworks, and one-file-per-property refactors.
- Test validation, transitions, recovery, and permission boundaries. A simulator smoke test does not replace physical-device acceptance of camera, email, and session behavior.

## Structure review — October 7, 2026

Reviewed the package dependency graph, app dependency construction, onboarding model and screens, Supabase service, existing tests, and CI. The current feature follows the boundaries above: no SDK imports or queries in views/core, one app-owned onboarding model, a service fake for workflow tests, and database authorization tests independent of the UI. No production-code refactor is required before the next feature.

Keep photo submission and review separate from the existing onboarding model. When authenticated features expand, introduce app-level session/navigation state at the composition boundary so onboarding does not become the owner of discovery, chat, or moderation.
