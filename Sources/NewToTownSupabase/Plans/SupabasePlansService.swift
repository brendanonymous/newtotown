import Foundation
import NewToTownCore
import Supabase

public final class SupabasePlansService: PlansService {
    private let functions: FunctionsClient
    private let accountID: UUID
    private let projectURL: URL
    init(client: SupabaseClient, accountID: UUID, configuration: SupabaseConfiguration, session: URLSession = .shared) {
        self.accountID = accountID
        projectURL = configuration.projectURL
        functions = accountFunctionsClient(client: client, accountID: accountID, configuration: configuration, session: session)
    }
    public func load() async throws -> PlansPage { try await invoke(Command(action: "list")) }
    public func save(body: String, retryID: UUID) async throws -> PlansPage {
        guard PlanText.isValid(body) else { throw MessagingError.invalidMessage }
        return try await invoke(Command(action: "save", body: body, retryID: retryID))
    }
    public func remove() async throws -> PlansPage { try await invoke(Command(action: "remove")) }
    private func invoke(_ command: Command) async throws -> PlansPage {
        let page: PlansPage = try await functions.invoke("invite-notes", options: FunctionInvokeOptions(body: command, timeoutInterval: 45))
        guard page.own.map({ $0.authorID == accountID && avatarAllowed($0.photoURL, owner: accountID) }) ?? true,
            avatarAllowed(page.ownPhotoURL, owner: accountID),
            page.plans.count <= 100,
            Set(page.plans.map(\.authorID)).count == page.plans.count,
            page.plans.allSatisfy({ $0.authorID != accountID && PlanText.isValid($0.body) && avatarAllowed($0.photoURL, owner: $0.authorID) })
        else { throw MessagingError.connection }
        return page
    }
    private func avatarAllowed(_ url: URL?, owner: UUID) -> Bool {
        guard let url else { return true }
        return url.scheme == "https" && url.host == projectURL.host
            && url.path.lowercased() == "/storage/v1/object/sign/private-photos/\(owner.uuidString.lowercased())/profile.jpg"
    }
}
private struct Command: Encodable {
    let action: String
    var body: String? = nil
    var retryID: UUID? = nil
    enum CodingKeys: String, CodingKey { case action, body; case retryID = "retry_id" }
}
