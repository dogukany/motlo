import SwiftUI
import UIKit

// Nonisolated: SwiftUI resolves a colour for light or dark on its render
// thread, and a provider tied to the main actor traps there.
nonisolated extension Color {
    /// The asset catalogue's accent is close to it, adjusted for dark mode.
    static let brand = Color(red: 0x2E / 255, green: 0x6F / 255, blue: 0xE8 / 255)

    static let canvas = Color(light: 0xF2F4F7, dark: 0x0C0D10)
    static let surface = Color(light: 0xFFFFFF, dark: 0x1B1D21)
    /// A sheet that types one number (the odometer): the surface with a
    /// breath of the brand blue, lighter than the all-blue that smothered.
    static let sheet = Color(light: 0xF2F6FE, dark: 0x1D2535)
    static let tile = Color(light: 0xEEF0F3, dark: 0x2A2D33)
    static let hairline = Color(light: 0xE4E7EC, dark: 0x30333A)
    static let ink = Color(light: 0x1C1E22, dark: 0xECEDF0)
    static let inkMuted = Color(light: 0x1C1E22, dark: 0xECEDF0, opacity: 0.55)
    /// Darker than iOS's orange in light mode so small text reads on white (4.8:1).
    static let attention = Color(light: 0xB05C00, dark: 0xFF9F0A)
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
}
