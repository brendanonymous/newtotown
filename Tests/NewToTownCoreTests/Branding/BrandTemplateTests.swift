import Foundation
import Testing
@testable import NewToTownCore

@Test func templatesAreCompleteAndKeepDefaultUndecorated() {
    #expect(BrandTemplate.selected(for: nil).id == "men")
    #expect(BrandTemplate.selected(for: .male).id == "men")
    #expect(BrandTemplate.selected(for: .female).id == "women")
    #expect(!BrandTemplate.men.watermark.enabled)
    #expect(BrandTemplate.women.watermark.enabled)
    for template in [BrandTemplate.men, .women] {
        #expect((0...0.25).contains(template.watermark.opacity))
        #expect(template.copy.slides.count == 3)
        #expect(!template.copy.plansAudience.isEmpty)
        for colors in [template.colors.background, template.colors.inputSurface, template.colors.accent,
                       template.colors.text, template.colors.secondaryText, template.colors.primary] {
            #expect(colors.count == 2)
            #expect(colors.allSatisfy { $0.count == 6 && Int($0, radix: 16) != nil })
        }
    }
}

@Test func privateSignupDetailsRoundTripWithoutAddingGenderToEditableProfile() throws {
    let details = SignupDetails(userID: UUID(), gender: .female)
    let restored = try JSONDecoder().decode(SignupDetails.self, from: JSONEncoder().encode(details))
    #expect(restored == details && restored.isAdult && restored.city == "Scottsdale")
    let legacy = Data(#"{"id":"00000000-0000-0000-0000-000000000001","first_name":"Alex","job_title":"Designer","goal":"Find a hiking buddy.","date_of_birth":"1990-01-01","city":"Scottsdale","platonic_agreement":true}"#.utf8)
    let profile = try JSONDecoder().decode(Profile.self, from: legacy)
    let raw = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(profile)) as? [String: Any])
    #expect(raw["gender"] == nil)
}
