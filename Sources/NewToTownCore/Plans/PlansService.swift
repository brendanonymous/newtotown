import Foundation

public struct Plan: Decodable, Equatable, Identifiable, Sendable {
    public var id: UUID { authorID }
    public let authorID: UUID
    public let firstName: String
    public let body: String
    public let updatedAt: String
    public let expiresAt: String
    public let photoURL: URL?

    public init(authorID: UUID, firstName: String, body: String, updatedAt: String, expiresAt: String, photoURL: URL? = nil) {
        self.authorID = authorID
        self.firstName = firstName
        self.body = body
        self.updatedAt = updatedAt
        self.expiresAt = expiresAt
        self.photoURL = photoURL
    }
    enum CodingKeys: String, CodingKey {
        case body
        case photoURL = "photo_url"
        case authorID = "author_id", firstName = "first_name", updatedAt = "updated_at", expiresAt = "expires_at"
    }
}

public struct PlansPage: Decodable, Sendable {
    public let own: Plan?
    public let ownPhotoURL: URL?
    public let plans: [Plan]
    public init(own: Plan?, plans: [Plan], ownPhotoURL: URL? = nil) {
        self.own = own; self.plans = plans; self.ownPhotoURL = ownPhotoURL
    }
    enum CodingKeys: String, CodingKey {
        case own
        case plans = "notes" // Keep the existing server wire contract additive.
        case ownPhotoURL = "own_photo_url"
    }
}

public protocol PlansService: Sendable {
    func load() async throws -> PlansPage
    func save(body: String, retryID: UUID) async throws -> PlansPage
    func remove() async throws -> PlansPage
}

public enum PlanText {
    public static let maximumLength = 120
    public static func normalized(_ value: String) -> String {
        let whitespace = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\u{FEFF}"))
        return value.components(separatedBy: whitespace).filter { !$0.isEmpty }.joined(separator: " ")
    }
    public static func isValid(_ value: String) -> Bool {
        !normalized(value).isEmpty && !value.contains("\0") && value.unicodeScalars.count <= maximumLength
    }
}
