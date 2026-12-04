import Foundation
import Testing
@testable import NewToTownCore

@Test func inviteTextMatchesUnicodeScalarLimit() {
    #expect(PlanText.isValid(String(repeating: "😀", count: 120)))
    #expect(!PlanText.isValid(String(repeating: "😀", count: 121)))
    #expect(!PlanText.isValid(" \n\t"))
    #expect(!PlanText.isValid("\u{FEFF}\u{2003}"))
    #expect(!PlanText.isValid("bad\0"))
    #expect(PlanText.normalized("  golf\n this   Sat ") == "golf this Sat")
}

private actor NoteFixture: PlansService {
    let peer = UUID()
    var retryIDs: [UUID] = []
    var failSave = true
    var held: CheckedContinuation<PlansPage, any Error>?
    var holdLoad = false
    func page() -> PlansPage {
        PlansPage(own: nil, plans: [Plan(authorID: peer, firstName: "Alex", body: "Golf Saturday?", updatedAt: "2026-11-25T10:00:00Z", expiresAt: "2099-11-26T10:00:00Z")])
    }
    func load() async throws -> PlansPage {
        if holdLoad { return try await withCheckedThrowingContinuation { held = $0 } }
        return page()
    }
    func save(body: String, retryID: UUID) throws -> PlansPage {
        retryIDs.append(retryID)
        if failSave { failSave = false; throw MessagingError.connection }
        return page()
    }
    func remove() -> PlansPage { PlansPage(own: nil, plans: []) }
    func hold() { holdLoad = true }
    func waiting() -> Bool { held != nil }
    func release() { held?.resume(returning: page()); held = nil }
}

@Test @MainActor func invitationSaveRetriesSameContentWithoutExtendingLifetime() async {
    let service = NoteFixture()
    let model = PlansModel(service: service)
    model.draft = "  Golf\nSaturday? "
    #expect(!(await model.save()))
    #expect(model.draft == "  Golf\nSaturday? ")
    #expect(await model.save())
    let ids = await service.retryIDs
    #expect(ids.count == 2 && ids[0] == ids[1])
    #expect(await model.remove())
    #expect(model.plans.isEmpty)
}

@Test @MainActor func invitationResetAndReportsRejectLatePrivateData() async {
    let service = NoteFixture()
    await service.hold()
    let model = PlansModel(service: service)
    let task = Task { await model.load() }
    while !(await service.waiting()) { await Task.yield() }
    model.reset()
    await service.release()
    await task.value
    #expect(!model.hasLoaded && model.plans.isEmpty)
    let other = NoteFixture()
    let reported = PlansModel(service: other)
    await reported.load()
    reported.excludeProfiles([other.peer])
    await reported.load()
    #expect(reported.plans.isEmpty)
}

@Test @MainActor func backgroundingClearsPeerNotesAndPreservesEditorDraft() async {
    let model = PlansModel(service: NoteFixture())
    await model.load()
    model.draft = "Concert tonight?"
    model.suspend()
    #expect(model.plans.isEmpty && !model.hasLoaded)
    #expect(model.draft == "Concert tonight?")
    await model.load()
    #expect(!model.plans.isEmpty && model.draft == "Concert tonight?")
}

@Test @MainActor func onlyNonemptyUnexpiredPlansJoinTheCollection() async throws {
    let expiry = try #require(MessageText.date("2026-11-26T10:00:00Z"))
    let owner = UUID(), activeID = UUID(), expiredID = UUID(), blankID = UUID()
    struct Fixture: PlansService {
        let page: PlansPage
        func load() async throws -> PlansPage { page }
        func save(body: String, retryID: UUID) async throws -> PlansPage { page }
        func remove() async throws -> PlansPage { page }
    }
    let own = Plan(authorID: owner, firstName: "You", body: "Golf?", updatedAt: "2026-11-25T10:00:00Z", expiresAt: "2026-11-26T10:00:00Z")
    let active = Plan(authorID: activeID, firstName: "Alex", body: "Concert tonight?", updatedAt: own.updatedAt, expiresAt: "2026-11-27T10:00:00Z")
    let expired = Plan(authorID: expiredID, firstName: "Sam", body: "Old plan", updatedAt: own.updatedAt, expiresAt: own.expiresAt)
    let blank = Plan(authorID: blankID, firstName: "Jamie", body: "  ", updatedAt: own.updatedAt, expiresAt: active.expiresAt)
    let photo = URL(string: "https://example.test/owner/profile.jpg")!
    let model = PlansModel(service: Fixture(page: PlansPage(own: own, plans: [active, expired, blank], ownPhotoURL: photo)))
    await model.load()
    #expect(model.activePlans(at: expiry).map(\.id) == [activeID])
    #expect(model.activeOwn(at: expiry) == nil)
    #expect(model.activeOwn(at: expiry.addingTimeInterval(-1)) == own)
    #expect(model.ownPhotoURL == photo) // The composer remains available after its plan expires.
    model.excludeProfiles([activeID])
    #expect(model.activePlans(at: expiry).isEmpty)
}
