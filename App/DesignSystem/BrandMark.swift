import SwiftUI

/// Shared monogram artwork used by the welcome screen and navigation headers.
struct BrandMark: View {
    @Environment(\.brandTheme) private var theme
    var size: CGFloat = 116

    var body: some View {
        Image(theme.template.id == "women" ? "BrandLogoWomen" : "BrandLogo")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityLabel("NewToTown")
            .accessibilityIdentifier("brand.\(theme.template.id)")
    }
}

struct BrandNavigationLogo: ToolbarContent {
    var body: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            BrandMark(size: 42)
        }
    }
}
