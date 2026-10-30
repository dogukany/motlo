import SwiftUI
import UIKit

// Nonisolated: SwiftUI resolves a colour for light or dark on its render
// thread, and a provider tied to the main actor traps there.
nonisolated extension Color {
    /// The asset catalogue's accent is close to it, adjusted for dark mode.
    static let brand = Color(red: 0x2E / 255, green: 0x6F / 255, blue: 0xE8 / 255)

    static let canvas = Color(light: 0xF2F4F7, dark: 0x0C0D10)
    static let surface = Color(light: 0xFFFFFF, dark: 0x1B1D21)
    static let tile = Color(light: 0xEEF0F3, dark: 0x2A2D33)
    static let hairline = Color(light: 0xE4E7EC, dark: 0x30333A)
    /// The entry sheets' number card: a pale tint of the brand blue, its
    /// digits a deep blue, the rest a muted one; deepened for dark mode.
    /// Measured on the tint: digits 7.8:1, small text 4.9 to 5.6:1.
    static let numberTint = Color(light: 0xDCE7FB, dark: 0x1A2A4A)
    static let numberInk = Color(light: 0x17408F, dark: 0xD6E4FF)
    static let numberMuted = Color(light: 0x35589C, dark: 0xA9C4F2)
    /// Blue that reads on the tint in both appearances.
    static let numberAccent = Color(light: 0x1D5BD0, dark: 0x7FAEFF)
    /// `overdue` deepened so a small line reads on the tint (4.5:1).
    static let numberWrong = Color(light: 0xC42B20, dark: 0xFF6B5E)
    /// The entry sheets' keys: a step darker than the canvas, not white.
    static let key = Color(light: 0xE2E5EA, dark: 0x2A2D33)
    static let ink = Color(light: 0x1C1E22, dark: 0xECEDF0)
    static let inkMuted = Color(light: 0x1C1E22, dark: 0xECEDF0, opacity: 0.55)
    static let overdue = Color(light: 0xD7372B, dark: 0xFF6B5E)

    init(light: UInt32, dark: UInt32, opacity: CGFloat = 1) {
        self.init(UIColor { @Sendable traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light, alpha: opacity)
        })
    }
}

nonisolated extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }
}

extension View {
    /// A number that lines up and doesn't jump as it changes.
    func figure() -> some View {
        monospacedDigit().contentTransition(.numericText())
    }

    /// The one large amount a card or a detail leads with; one size everywhere.
    func heroFigure() -> some View {
        font(.title.weight(.bold)).figure()
    }
}
