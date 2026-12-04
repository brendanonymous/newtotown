import Foundation

/// Owner-only profile preference. It never participates in discovery eligibility.
public enum AccountGender: String, Codable, CaseIterable, Sendable {
    case male = "m", female = "f"
}

public struct BrandTemplate: Decodable, Sendable {
    public struct Colors: Decodable, Sendable {
        public let background, inputSurface, accent, text, secondaryText, primary: [String]
    }
    public struct Watermark: Decodable, Sendable {
        public let enabled: Bool
        public let opacity: Double
    }
    public struct Slide: Decodable, Sendable {
        public let symbol, title, message: String
    }
    public struct Copy: Decodable, Sendable {
        public let welcomeTitle, profilePrompt, profilePlaceholder: String
        public let plansTitle, plansPrompt, plansPlaceholder, plansAudience: String
        public let slides: [Slide]
    }
    public let id, name: String
    public let colors: Colors
    public let watermark: Watermark
    public let copy: Copy

    public static let men = load("Men")
    public static let women = load("Women")
    public static func selected(for gender: AccountGender?) -> BrandTemplate {
        gender == .female ? women : men
    }

    private static func load(_ directory: String) -> BrandTemplate {
        // These are versioned, bundled admin templates; invalid edits fail validation in CI.
        guard let url = Bundle.module.url(forResource: "theme", withExtension: "json", subdirectory: "Templates/\(directory)"),
            let data = try? Data(contentsOf: url),
            let template = try? JSONDecoder().decode(BrandTemplate.self, from: data)
        else { preconditionFailure("Invalid branding template: \(directory)") }
        return template
    }
}
