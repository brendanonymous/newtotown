import Foundation
import Testing
import NewToTownCore
@testable import NewToTownSupabase

@Test func inviteTransportPinsAccountAndSendsOnlyContentAndRetryKey() async throws {
    let fixture = try MessagingHTTPFixture()
    _ = try await fixture.signIn()
    try fixture.respond(["own": NSNull(), "notes": []])
    let service = SupabasePlansService(client: fixture.client, accountID: fixture.owner,
        configuration: fixture.configuration, session: fixture.session)
    let retry = UUID()
    _ = try await service.save(body: "Drinks tonight?", retryID: retry)
    let request = try #require(fixture.functionRequests.first)
    #expect(request.url?.path == "/functions/v1/invite-notes")
    let raw = try #require(JSONSerialization.jsonObject(with: request.httpBody!) as? [String: Any])
    #expect(Set(raw.keys) == ["action", "body", "retry_id"])
    #expect(raw["retry_id"] as? String == retry.uuidString)
    _ = try await fixture.signIn(fixture.peer)
    await #expect(throws: (any Error).self) { try await service.load() }
    #expect(fixture.functionRequests.count == 1)
}

@Test func plansDecodeAvatarsAndRejectAnotherPersonsPhotoOrSelfie() async throws {
    let fixture = try MessagingHTTPFixture()
    _ = try await fixture.signIn()
    let service = SupabasePlansService(client: fixture.client, accountID: fixture.owner,
        configuration: fixture.configuration, session: fixture.session)
    func photo(_ owner: UUID, file: String = "profile.jpg") -> String {
        "\(fixture.configuration.projectURL.absoluteString)/storage/v1/object/sign/private-photos/\(owner.uuidString.lowercased())/\(file)?token=signature"
    }
    func response(_ peerPhoto: String) -> [String: Any] {
        ["own": NSNull(), "own_photo_url": photo(fixture.owner), "notes": [[
            "author_id": fixture.peer.uuidString, "first_name": "Alex", "body": "Golf?",
            "updated_at": "2026-11-25T10:00:00Z", "expires_at": "2026-11-26T10:00:00Z",
            "photo_url": peerPhoto,
        ]]]
    }
    try fixture.respond(response(photo(fixture.peer)))
    let page = try await service.load()
    #expect(page.ownPhotoURL?.absoluteString == photo(fixture.owner))
    #expect(page.plans.first?.photoURL?.absoluteString == photo(fixture.peer))
    for invalid in [photo(fixture.owner), photo(fixture.peer, file: "selfie.jpg"), "https://other.example/profile.jpg"] {
        try fixture.respond(response(invalid))
        await #expect(throws: MessagingError.connection) { try await service.load() }
    }
}
