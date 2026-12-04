import NewToTownCore
import SwiftUI

struct ProfileForm: View {
    @Environment(\.brandTheme) private var theme
    @Binding var draft: ProfileDraft

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            field("First name", placeholder: "What should we call you?", text: $draft.firstName)
                .textContentType(.givenName)
                .accessibilityIdentifier("profile.firstName")
            field("Job title", placeholder: "e.g. Designer, teacher, retired", text: $draft.jobTitle)
            VStack(alignment: .leading, spacing: 8) {
                Text(theme.copy.profilePrompt).font(.headline)
                TextField(
                    theme.copy.profilePlaceholder, text: $draft.goal,
                    axis: .vertical
                )
                .lineLimit(3...6)
                .textFieldStyle(BrandTextFieldStyle())
                Text("10–280 characters").font(.caption).foregroundStyle(theme.secondaryInk)
            }
            DatePicker("Birthday", selection: birthday, in: ...Date.now, displayedComponents: .date)
                .environment(\.calendar, BirthDate.calendar)
                .environment(\.timeZone, BirthDate.calendar.timeZone)
            Text("Your birthday stays private.")
                .font(.footnote)
                .foregroundStyle(theme.secondaryInk)
            Label("Scottsdale, Arizona", systemImage: "mappin")
        }
    }

    private var birthday: Binding<Date> {
        Binding(
            get: { BirthDate.parse(draft.dateOfBirth) ?? Date.now },
            set: { draft.dateOfBirth = BirthDate.string(from: $0) }
        )
    }

    private func field(_ title: String, placeholder: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            TextField(placeholder, text: text).textFieldStyle(BrandTextFieldStyle())
        }
    }
}
