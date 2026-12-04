import SwiftUI

/// Shared treatment for profile photos and private selfie previews.
private struct BrandPhotoStyle: ViewModifier {
    @Environment(\.brandTheme) private var theme
    func body(content: Content) -> some View {
        content
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .shadow(color: theme.ink.opacity(0.50), radius: 10, x: 0, y: 2)
    }
}

extension View {
    func brandPhotoStyle() -> some View {
        modifier(BrandPhotoStyle())
    }
}
