import SwiftUI

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

enum PlayfulTheme {
    static let canvasWarm = Color(hex: 0xFFF8EE)
    static let canvasSoft = Color(hex: 0xFFFDF8)
    static let ink = Color(hex: 0x2B2542)
    static let mutedInk = Color(hex: 0x6B6485)
    static let cardSurface = Color.white.opacity(0.92)
    static let coralSOS = Color(hex: 0xFF5D7A)
    static let coralSOSDeep = Color(hex: 0xD6335A)
    static let sunnyGold = Color(hex: 0xFFC53D)
    static let sunnyGoldDeep = Color(hex: 0xE09100)
    static let mint = Color(hex: 0x2EC4B6)
    static let mintDeep = Color(hex: 0x168A80)
    static let sky = Color(hex: 0x4CC9F0)
    static let lavender = Color(hex: 0x9775FA)
    static let peach = Color(hex: 0xFF9F68)

    static let rainbowColors: [Color] = [
        Color(hex: 0x22B8CF),
        Color(hex: 0x51CF66),
        Color(hex: 0xFFD43B),
        Color(hex: 0xFF8787),
        Color(hex: 0xB197FC)
    ]
}

struct RoundedFontModifier: ViewModifier {
    let size: CGFloat
    let weight: Font.Weight

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight, design: .rounded))
    }
}

extension View {
    func playfulFont(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> some View {
        modifier(RoundedFontModifier(size: size, weight: weight))
    }

    func tactileCard(tint: Color = .white, border: Color = .white.opacity(0.85), shadow: Color = Color(hex: 0x2B2542).opacity(0.08), radius: CGFloat = 24) -> some View {
        self
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(tint)
                    .overlay(
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .strokeBorder(border, lineWidth: 1.5)
                    )
                    .shadow(color: shadow, radius: 14, x: 0, y: 7)
            )
    }
}
