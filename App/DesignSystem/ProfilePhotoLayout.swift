import SwiftUI

/// The existing 300-point viewport is shared by profile cards, previews, and cropping.
enum ProfilePhotoLayout {
    static let height: CGFloat = 300
}

struct ProfilePhotoFrame<Content: View>: View {
    @Environment(\.brandTheme) private var theme
    @ViewBuilder let content: () -> Content
    var body: some View {
        GeometryReader { geometry in
            content().frame(width: geometry.size.width, height: geometry.size.height).clipped()
        }
        .frame(height: ProfilePhotoLayout.height)
        .background(theme.sage.opacity(0.22))
        .brandPhotoStyle()
    }
}
