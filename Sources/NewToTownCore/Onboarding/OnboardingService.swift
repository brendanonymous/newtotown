import Foundation

/// The onboarding state machine can be tested without sending mail or creating users.
public protocol OnboardingService: Sendable {
    func currentUserID() async throws -> UUID?
    func sendCode(to identifier: SignInIdentifier) async throws
    func verifyCode(_ code: String, identifier: SignInIdentifier) async throws -> UUID
    func signupDetails(for userID: UUID) async throws -> SignupDetails?
    /// First write wins; saved answers cannot be changed by the member.
    func saveSignupDetails(_ details: SignupDetails) async throws
    func profile(for userID: UUID) async throws -> Profile?
    func hasAcceptedAgreement(for userID: UUID) async throws -> Bool
    func acceptAgreement(for userID: UUID) async throws
    func save(_ profile: Profile) async throws
    /// Deletes the authenticated account, then clears this device’s session.
    func deleteAccount() async throws
    func signOut() async throws
}
