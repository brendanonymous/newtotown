import NewToTownCore
import SwiftUI

struct SignupEligibilityView: View {
    @Environment(\.brandTheme) private var theme
    let model: OnboardingModel
    @State private var isAdult = Bool?.none
    @State private var gender: AccountGender?
    @State private var city = ""

    private var canContinue: Bool {
        isAdult == true && gender != nil && city == SignupDetails.pilotCity
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("Before we begin.").font(.system(.largeTitle, design: .serif))
                .foregroundStyle(theme.secondaryInk)
            VStack(alignment: .leading, spacing: 12) {
                Text("Are you 18 or older?").font(.headline)
                Picker("Are you 18 or older?", selection: $isAdult) {
                    Text("Yes").tag(Bool?.some(true))
                    Text("No").tag(Bool?.some(false))
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("signup.age")
                if isAdult == false {
                    Text("You must be 18 or older to join.").font(.footnote)
                }
            }
            VStack(alignment: .leading, spacing: 12) {
                Text("Are you male or female?").font(.headline)
                Picker("Gender", selection: $gender) {
                    Text("Male").tag(AccountGender?.some(.male))
                    Text("Female").tag(AccountGender?.some(.female))
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("signup.gender")
            }
            VStack(alignment: .leading, spacing: 12) {
                Text("Where are you located?").font(.headline)
                Picker("Location", selection: $city) {
                    Text("Select your city").tag("")
                    Text("Scottsdale, Arizona").tag(SignupDetails.pilotCity)
                    Text("Somewhere else").tag("elsewhere")
                }
                .accessibilityIdentifier("signup.city")
                if city == "elsewhere" {
                    Text("We’re only welcoming members in Scottsdale right now.").font(.footnote)
                }
            }
            Button("Continue") {
                Task {
                    await model.completeEligibility(
                        isAdult: isAdult == true, gender: gender, city: city)
                }
            }
            .buttonStyle(BrandActionButtonStyle(expands: true))
            .disabled(!canContinue || model.isBusy)
            .accessibilityIdentifier("signup.eligibility.continue")
        }
        .disabled(model.isBusy)
    }
}
