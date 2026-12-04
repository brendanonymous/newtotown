import NewToTownCore
import SwiftUI

struct DiscoveryPreferencesView: View {
    @Environment(\.brandTheme) private var theme
    @State private var model: DiscoveryPreferencesModel
    let interestsService: (any InterestsService)?
    let onSaved: () -> Void
    @Environment(\.dismiss) private var dismiss

    init(
        service: any DiscoveryPreferencesService, interestsService: (any InterestsService)? = nil,
        onSaved: @escaping () -> Void
    ) {
        _model = State(initialValue: DiscoveryPreferencesModel(service: service))
        self.interestsService = interestsService
        self.onSaved = onSaved
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Preferences").font(.system(.largeTitle, design: .serif))
                if let interestsService {
                    NavigationLink {
                        InterestEditorView(service: interestsService, kind: .filters, onSaved: onSaved)
                    } label: {
                        HStack {
                            Label("Interests", systemImage: "line.3.horizontal.decrease")
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption)
                        }.frame(minHeight: 44)
                    }
                    .accessibilityIdentifier("preferences.interests")
                    Divider()
                }
                Text("Age range").font(.headline)
                Text(
                    "Choose who appears in Discovery. Your existing connections and conversations stay available."
                )
                .foregroundStyle(theme.secondaryInk)
                VStack(alignment: .leading, spacing: 12) {
                    Text("Minimum age").font(.subheadline)
                    TextField("Minimum age", text: $model.minimumAge)
                        .keyboardType(.numberPad).textFieldStyle(BrandTextFieldStyle())
                        .accessibilityIdentifier("preferences.minimumAge")
                    Text("Maximum age").font(.subheadline)
                    TextField("No upper limit", text: $model.maximumAge)
                        .keyboardType(.numberPad).textFieldStyle(BrandTextFieldStyle())
                        .accessibilityIdentifier("preferences.maximumAge")
                    Text("Leave maximum age blank for no upper limit.")
                        .font(.caption).foregroundStyle(theme.secondaryInk)
                }
                .disabled(model.saved == nil || model.isBusy)
                if let validation = model.validationMessage {
                    Text(validation).font(.callout).foregroundStyle(.red)
                }
                if let error = model.errorMessage {
                    Text(error).font(.callout).foregroundStyle(.red)
                        .accessibilityIdentifier("preferences.error")
                    if model.saved == nil {
                        Button("Try again") { Task { await model.load() } }
                            .disabled(model.isBusy)
                    }
                }

                if model.isBusy { ProgressView() }
                Button("Save preferences") {
                    Task {
                        if await model.save() {
                            onSaved()
                            dismiss()
                        }
                    }
                }
                .buttonStyle(BrandActionButtonStyle()).tint(theme.primary)
                .foregroundStyle(model.canSave ? theme.background : theme.secondaryInk)
                .disabled(!model.canSave).opacity(model.canSave ? 1 : 0.75)
                .accessibilityIdentifier("preferences.save")
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .padding(28).frame(maxWidth: 520).frame(maxWidth: .infinity)
        }
        .brandedBackground().foregroundStyle(theme.ink)
        .scrollDismissesKeyboard(.interactively)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { BrandNavigationLogo() }
        .toolbar(.hidden, for: .tabBar)
        .task { await model.load() }
        .onDisappear { model.reset() }
        .privacySensitive()
    }
}
