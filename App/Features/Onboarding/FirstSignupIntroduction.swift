import NewToTownCore
import SwiftUI

/// Appears only until the authenticated account has a recorded acceptance.
struct FirstSignupIntroduction: View {
    @Environment(\.brandTheme) private var theme
    let isBusy: Bool
    let accept: @MainActor () async -> Void
    @State private var page = 0
    @ScaledMetric(relativeTo: .body) private var slideHeight: CGFloat = 340

    private var slides: [NewToTownCore.BrandTemplate.Slide] { theme.copy.slides }

    var body: some View {
        VStack(spacing: 24) {
            TabView(selection: $page) {
                ForEach(slides.indices, id: \.self) { index in
                    VStack(spacing: 20) {
                        Image(systemName: slides[index].symbol)
                            .font(.system(size: 42, weight: .light))
                            .accessibilityHidden(true)
                        Text(slides[index].title)
                            .font(.system(.largeTitle, design: .serif))
                        Text(slides[index].message)
                            .foregroundStyle(theme.secondaryInk)
                    }
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
                    .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: slideHeight)
            .disabled(isBusy)
            HStack(spacing: 8) {
                ForEach(slides.indices, id: \.self) { index in
                    Circle().fill(index == page ? theme.primary : theme.sage)
                        .frame(width: 6, height: 6)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Introduction page \(page + 1) of \(slides.count)")
            if page == slides.count - 1 {
                
                Button("I agree") { Task { await accept() } }
                    .accessibilityIdentifier("signup.acceptAgreement")
                    .buttonStyle(BrandActionButtonStyle())
                    .foregroundStyle(theme.background)
            } else {
                Button("Continue") { withAnimation { page += 1 } }
                    .buttonStyle(BrandActionButtonStyle())
                    .foregroundStyle(theme.background)
            }
        }
        .frame(maxWidth: .infinity)
        .disabled(isBusy)
    }
}
