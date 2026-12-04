import Foundation

/// Private, account-level answers. Recorded once before the introduction.
public struct SignupDetails: Codable, Equatable, Sendable {
    public static let pilotCity = "Scottsdale"
    public let userID: UUID
    public let gender: AccountGender
    public let isAdult: Bool
    public let city: String

    public init(userID: UUID, gender: AccountGender) {
        self.userID = userID
        self.gender = gender
        isAdult = true
        city = Self.pilotCity
    }

    enum CodingKeys: String, CodingKey {
        case userID = "user_id"
        case gender, city
        case isAdult = "is_adult"
    }
}
