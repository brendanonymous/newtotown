import Foundation
import Observation

@MainActor @Observable
public final class PlansModel {
    public private(set) var own: Plan?
    public private(set) var ownPhotoURL: URL?
    public private(set) var plans: [Plan] = []
    public var draft = ""
    public private(set) var isBusy = false
    public private(set) var hasLoaded = false
    public private(set) var errorMessage: String?
    private let service: any PlansService
    private var generation = UUID()
    private var excluded: Set<UUID> = []
    private var pending: (body: String, id: UUID)?

    public init(service: any PlansService) { self.service = service }

    public func activeOwn(at date: Date = .now) -> Plan? {
        own.flatMap { Self.isActive($0, at: date) ? $0 : nil }
    }
    public func activePlans(at date: Date = .now) -> [Plan] {
        plans.filter { Self.isActive($0, at: date) && !excluded.contains($0.authorID) }
    }
    private static func isActive(_ plan: Plan, at date: Date) -> Bool {
        PlanText.isValid(plan.body) && (MessageText.date(plan.expiresAt) ?? .distantPast) > date
    }
    public func beginEditing() { draft = activeOwn()?.body ?? ""; pending = nil }
    public func load() async {
        guard !isBusy else { return }
        await perform { try await self.service.load() }
    }
    @discardableResult public func save() async -> Bool {
        guard !isBusy else { return false }
        let body = PlanText.normalized(draft)
        guard PlanText.isValid(body) else {
            errorMessage = "Write a plan in 1–120 characters."
            return false
        }
        let retryID: UUID
        if let pending, pending.body == body { retryID = pending.id } else { retryID = UUID() }
        pending = (body, retryID)
        let success = await perform(clearOwnerOnFailure: false) { try await self.service.save(body: body, retryID: retryID) }
        if success { pending = nil }
        return success
    }
    @discardableResult public func remove() async -> Bool {
        guard !isBusy else { return false }
        return await perform(clearOwnerOnFailure: false) { try await self.service.remove() }
    }
    public func excludeProfiles(_ ids: Set<UUID>) {
        excluded.formUnion(ids)
        plans.removeAll { excluded.contains($0.authorID) }
    }
    /// Hide peer content on backgrounding without discarding an unfinished editor draft.
    public func suspend() {
        generation = UUID()
        plans = []; isBusy = false; hasLoaded = false
    }
    public func reset() {
        generation = UUID()
        own = nil; ownPhotoURL = nil; plans = []; draft = ""; pending = nil
        isBusy = false; hasLoaded = false; errorMessage = nil
    }
    @discardableResult private func perform(clearOwnerOnFailure: Bool = true, _ request: () async throws -> PlansPage) async -> Bool {
        let ticket = generation
        isBusy = true; errorMessage = nil
        defer { if generation == ticket { isBusy = false } }
        do {
            let page = try await request()
            try Task.checkCancellation()
            guard generation == ticket else { return false }
            own = page.own
            ownPhotoURL = page.ownPhotoURL
            plans = page.plans.filter { !excluded.contains($0.authorID) }
            hasLoaded = true
            return true
        } catch {
            guard generation == ticket else { return false }
            // Do not retain potentially newly restricted invitations on a failed refresh.
            if clearOwnerOnFailure { own = nil; ownPhotoURL = nil }
            plans = []; hasLoaded = false
            errorMessage = "Plans couldn’t be updated. Refresh and try again."
            return false
        }
    }
}
