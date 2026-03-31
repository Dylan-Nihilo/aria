import SwiftUI

enum AriaTheme {
    static let ink = Color(red: 0.12, green: 0.13, blue: 0.16)
    static let slate = Color(red: 0.36, green: 0.39, blue: 0.44)
    static let mist = Color(red: 0.60, green: 0.63, blue: 0.69)
    static let cloud = Color(red: 0.93, green: 0.94, blue: 0.96)
    static let pearl = Color(red: 0.975, green: 0.978, blue: 0.985)
    static let hairline = Color.black.opacity(0.07)

    static let blue = Color(red: 0.23, green: 0.44, blue: 0.83)
    static let red = Color(red: 0.72, green: 0.38, blue: 0.36)
    static let green = Color(red: 0.25, green: 0.56, blue: 0.43)
    static let orange = Color(red: 0.83, green: 0.55, blue: 0.28)
    static let purple = Color(red: 0.51, green: 0.42, blue: 0.69)

    static let canvas = LinearGradient(
        colors: [
            Color(red: 0.98, green: 0.99, blue: 1.0),
            Color.white,
            Color(red: 0.95, green: 0.96, blue: 0.98),
            Color(red: 0.985, green: 0.985, blue: 0.99)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let glow = RadialGradient(
        colors: [
            Color.white.opacity(0.65),
            Color(red: 0.94, green: 0.96, blue: 0.99).opacity(0.0)
        ],
        center: .top,
        startRadius: 10,
        endRadius: 420
    )

    static let ambientWash = LinearGradient(
        colors: [
            Color(red: 0.84, green: 0.89, blue: 0.98).opacity(0.14),
            Color(red: 0.95, green: 0.91, blue: 0.88).opacity(0.10),
            Color.clear
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

private struct AriaCardModifier: ViewModifier {
    let paddingAmount: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(paddingAmount)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(.white.opacity(0.25), lineWidth: 0.5)
            }
            .shadow(color: .black.opacity(0.06), radius: 16, x: 0, y: 8)
    }
}

extension View {
    func ariaCard(padding: CGFloat = 20) -> some View {
        modifier(AriaCardModifier(paddingAmount: padding))
    }
}
