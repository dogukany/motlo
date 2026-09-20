//
//  Palette.swift
//  motlo
//
//  motlo's colours. One flat colour per vehicle — no gradients, nothing to fall
//  out of step when a screen scrolls — and one neutral canvas the whole app
//  shares, so the vehicle's colour is the only colour that ever changes.
//

import MotloDomain
import SwiftUI

extension Color {
    /// motlo's own blue. The asset catalogue's accent is the same colour,
    /// adjusted for dark mode; this is the fixed value.
    static let brand = VehicleColor.blue.paint

    /// What screens sit on, and what a card is: one designed neutral pair,
    /// cooler and cleaner than the system's grouped grey.
    static let canvas = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.047, green: 0.051, blue: 0.063, alpha: 1)
            : UIColor(red: 0.949, green: 0.957, blue: 0.969, alpha: 1)
    })

    static let surface = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.105, green: 0.113, blue: 0.129, alpha: 1)
            : .white
    })
}

extension VehicleColor {
    /// The one colour the vehicle wears.
    var paint: Color {
        switch self {
        case .blue: Color(red: 0x2E / 255, green: 0x6F / 255, blue: 0xE8 / 255)
        case .navy: Color(red: 0x2A / 255, green: 0x3A / 255, blue: 0x63 / 255)
        case .teal: Color(red: 0x16 / 255, green: 0x80 / 255, blue: 0x8C / 255)
        case .green: Color(red: 0x1F / 255, green: 0x7A / 255, blue: 0x52 / 255)
        case .red: Color(red: 0xCC / 255, green: 0x3A / 255, blue: 0x2E / 255)
        case .maroon: Color(red: 0x8C / 255, green: 0x2F / 255, blue: 0x3F / 255)
        case .graphite: Color(red: 0x5A / 255, green: 0x64 / 255, blue: 0x6F / 255)
        case .black: Color(red: 0x20 / 255, green: 0x24 / 255, blue: 0x28 / 255)
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .blue: "Blue"
        case .navy: "Navy"
        case .teal: "Turquoise"
        case .green: "Green"
        case .red: "Red"
        case .maroon: "Maroon"
        case .graphite: "Gray"
        case .black: "Black"
        }
    }
}
