import SwiftUI

/// Compact action buttons share one shape, including disabled and pressed states.
/// Native navigation, menu, and photo controls retain their platform behavior.
struct BrandActionButtonStyle: ButtonStyle {
    @Environment(\.brandTheme) private var theme
    enum Tone { case primary, secondary }
    var tone: Tone = .primary
    var expands = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .padding(.horizontal, 18).padding(.vertical, 10)
            .frame(maxWidth: expands ? .infinity : nil, minHeight: 44)
            .foregroundStyle(tone == .primary ? theme.background : theme.ink)
            .background(
                tone == .primary ? theme.primary : theme.sage.opacity(0.18),
                in: RoundedRectangle(cornerRadius: BrandTheme.buttonCornerRadius, style: .continuous)
            )
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.45)
    }
}
