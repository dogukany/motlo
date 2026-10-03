//
//  Palette.swift
//  motlo
//
//  motlo's colours: the brand blue the Garage wears, the lighter blue its
//  gradient starts from (the icon's), and the neutral pair every screen sits on
//  — cooler and cleaner than the system's grouped grey.
//

import SwiftUI

extension Color {
    /// The fixed brand value. The asset catalogue's accent is close to it,
    /// adjusted for dark mode.
    nonisolated static let brand = Color(red: 0x2E / 255, green: 0x6F / 255, blue: 0xE8 / 255)
    nonisolated static let brandLight = Color(red: 0x4B / 255, green: 0x9D / 255, blue: 0xFD / 255)

    static let canvas = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.047, green: 0.051, blue: 0.063, alpha: 1)
            : UIColor(red: 0.949, green: 0.957, blue: 0.969, alpha: 1)
    })

    /// What a card is on that canvas.
    static let surface = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.105, green: 0.113, blue: 0.129, alpha: 1)
            : .white
    })
}

extension LinearGradient {
    /// The icon's blue, top to bottom. Only behind the mascot.
    static var brand: LinearGradient {
        LinearGradient(colors: [.brandLight, .brand], startPoint: .top, endPoint: .bottom)
    }
}
