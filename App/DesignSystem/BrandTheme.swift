import NewToTownCore
import SwiftUI
import UIKit

struct BrandTheme {
    static let textCornerRadius: CGFloat = 16
    static let buttonCornerRadius: CGFloat = 16
    let template: BrandTemplate
    var background: Color { adaptive(template.colors.background) }
    var inputSurface: Color { adaptive(template.colors.inputSurface) }
    var sage: Color { adaptive(template.colors.accent) }
    var ink: Color { adaptive(template.colors.text) }
    var secondaryInk: Color { adaptive(template.colors.secondaryText) }
    var primary: Color { adaptive(template.colors.primary) }
    var copy: BrandTemplate.Copy { template.copy }

    private func adaptive(_ values: [String]) -> Color {
        Color(UIColor { traits in
            let value = values[traits.userInterfaceStyle == .dark ? 1 : 0]
            let hex = Int(value, radix: 16) ?? 0x293B30
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }
}

private struct BrandThemeKey: EnvironmentKey {
    static let defaultValue = BrandTheme(template: .men)
}
extension EnvironmentValues {
    var brandTheme: BrandTheme {
        get { self[BrandThemeKey.self] }
        set { self[BrandThemeKey.self] = newValue }
    }
}

/// Original decorative linework. Never intercepts touch or accessibility focus.
struct BrandWatermark: View {
    @Environment(\.brandTheme) private var theme
    var body: some View {
        if theme.template.id == "women" && theme.template.watermark.enabled {
            Canvas { context, size in
                var hills = Path()
                hills.move(to: CGPoint(x: 0, y: size.height * 0.75))
                hills.addCurve(to: CGPoint(x: size.width, y: size.height * 0.62),
                    control1: CGPoint(x: size.width * 0.35, y: size.height * 0.05),
                    control2: CGPoint(x: size.width * 0.65, y: size.height * 1.15))
                hills.addLine(to: CGPoint(x: size.width, y: size.height))
                hills.addLine(to: CGPoint(x: 0, y: size.height))
                hills.closeSubpath()
                context.fill(hills, with: .color(theme.sage))
                var stem = Path()
                stem.move(to: CGPoint(x: 28, y: size.height))
                stem.addQuadCurve(to: CGPoint(x: 48, y: 16), control: CGPoint(x: 12, y: size.height * 0.4))
                context.stroke(stem, with: .color(theme.primary), lineWidth: 2)
                for index in 0..<6 {
                    let y = CGFloat(index) * 18 + 24
                    let x: CGFloat = index.isMultiple(of: 2) ? 24 : 42
                    let leaf = Path(ellipseIn: CGRect(x: x, y: y, width: 22, height: 10))
                    context.fill(leaf, with: .color(theme.primary))
                }
            }
            .frame(height: 150)
            .opacity(theme.template.watermark.opacity)
            .allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

private struct BrandedBackground: ViewModifier {
    @Environment(\.brandTheme) private var theme
    func body(content: Content) -> some View {
        content.background {
            theme.background.overlay(alignment: .bottom) { BrandWatermark() }
                .ignoresSafeArea()
        }
        .toolbarBackground(theme.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
    }
}
extension View {
    func brandedBackground() -> some View { modifier(BrandedBackground()) }
}
