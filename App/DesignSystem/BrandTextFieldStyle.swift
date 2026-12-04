import SwiftUI

/// Shared appearance for single-line and expanding text inputs.
struct BrandTextFieldStyle: TextFieldStyle {
    @Environment(\.brandTheme) private var theme
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration
            .textFieldStyle(.plain)
            .padding(12)
            .background(
                theme.inputSurface.opacity(0.65),
                in: RoundedRectangle(cornerRadius: BrandTheme.textCornerRadius)
            )
            .overlay {
                RoundedRectangle(cornerRadius: BrandTheme.textCornerRadius)
                    .strokeBorder(theme.sage.opacity(0.7), lineWidth: 1)
                    .allowsHitTesting(false)
            }
    }
}
