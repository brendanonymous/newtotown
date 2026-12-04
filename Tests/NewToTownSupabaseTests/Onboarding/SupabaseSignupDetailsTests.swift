import Foundation
import NewToTownCore
import Testing

@testable import NewToTownSupabase

@Test func signupDetailsRestoreOnlyOwnerAnswersAndSaveWithFirstWriteWins() async throws {
    let fixture = try MessagingHTTPFixture()
    _ = try await fixture.signIn()
    let service = SupabaseOnboardingService(client: fixture.client)
    let details = SignupDetails(userID: fixture.owner, gender: .female)
    fixture.respondRaw(try JSONEncoder().encode([details]), path: "/rest/v1/signup_details")
    #expect(try await service.signupDetails(for: fixture.owner) == details)
    let read = try #require(fixture.requests(to: "/rest/v1/signup_details").last)
    let readURL = try #require(read.url)
    let parameters = try #require(URLComponents(url: readURL, resolvingAgainstBaseURL: false)?.queryItems)
    #expect(parameters.contains { $0.name == "user_id" && $0.value?.lowercased() == "eq.\(fixture.owner.uuidString.lowercased())" })
    #expect(parameters.contains { $0.name == "limit" && $0.value == "1" })
    fixture.respondRaw(Data(), path: "/rest/v1/signup_details", method: "POST", status: 201)
    try await service.saveSignupDetails(details)
    let write = try #require(fixture.requests(to: "/rest/v1/signup_details").last)
    #expect(write.httpMethod == "POST")
    #expect(write.value(forHTTPHeaderField: "Prefer")?.contains("resolution=ignore-duplicates") == true)
    #expect(URLComponents(url: try #require(write.url), resolvingAgainstBaseURL: false)?.queryItems?
        .contains { $0.name == "on_conflict" && $0.value == "user_id" } == true)
    let payload = try JSONDecoder().decode(SignupDetails.self, from: #require(write.httpBody))
    #expect(payload == details)
}

@Test func ownerProfileReadDoesNotRequireUndeployedGenderColumn() async throws {
    let fixture = try MessagingHTTPFixture()
    let service = SupabaseOnboardingService(client: fixture.client)
    fixture.respondRaw(Data("[]".utf8), path: "/rest/v1/profiles")
    #expect(try await service.profile(for: fixture.owner) == nil)
    let request = try #require(fixture.requests(to: "/rest/v1/profiles").last)
    let select = URLComponents(url: try #require(request.url), resolvingAgainstBaseURL: false)?
        .queryItems?.first { $0.name == "select" }?.value
    #expect(select?.contains("gender") == false)
}

@Test func failedSignupDetailsReadIsNotTreatedAsUnansweredGender() async throws {
    let fixture = try MessagingHTTPFixture()
    let service = SupabaseOnboardingService(client: fixture.client)
    try fixture.respond(["code": "PGRST205", "message": "Table not found"], status: 404,
                        path: "/rest/v1/signup_details")
    await #expect(throws: (any Error).self) {
        _ = try await service.signupDetails(for: fixture.owner)
    }
}
