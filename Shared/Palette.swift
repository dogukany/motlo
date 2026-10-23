//
//  Palette.swift
//  motlo
//
//  motlo's colours. The brand blue the Garage wears and every action takes;
//  around it, cool neutrals that suit it: a light grey canvas, white cards, a
//  near-black ink. Lists stay grey; colour means something to do (blue) or
//  something close or overdue (orange, red).
//

import SwiftUI
import UIKit

extension Color {
    /// The fixed brand value. The asset catalogue's accent is close to it,
    /// adjusted for dark mode.
    nonisolated static let brand = Color(red: 0x2E / 255, green: 0x6F / 255, blue: 0xE8 / 255)
    nonisolated static let brandLight = Color(red: 0x4B / 255, green: 0x9D / 255, blue: 0xFD / 255)

    static let canvas = Color(light: 0xF2F4F7, dark: 0x0C0D10)
    /// What a card is on that canvas.
    static let surface = Color(light: 0xFFFFFF, dark: 0x1B1D21)
    /// A row icon's tile.
    static let tile = Color(light: 0xEEF0F3, dark: 0x2A2D33)
    static let hairline = Color(light: 0xE4E7EC, dark: 0x30333A)
    static let ink = Color(light: 0x1C1E22, dark: 0xECEDF0)
    static let inkMuted = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(hex: 0xECEDF0).withAlphaComponent(0.55)
            : UIColor(hex: 0x1C1E22).withAlphaComponent(0.55)
    })
    /// Close to due.
    static let attention = Color(light: 0xE07800, dark: 0xFF9F0A)
    /// Past due.
    static let overdue = Color(light: 0xD7372B, dark: 0xFF6B5E)

    init(light: UInt32, dark: UInt32) {
        self.init(UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

extension LinearGradient {
    /// The icon's blue, top to bottom. Only behind the mascot.
    static var brand: LinearGradient {
        LinearGradient(colors: [.brandLight, .brand], startPoint: .top, endPoint: .bottom)
    }
}
