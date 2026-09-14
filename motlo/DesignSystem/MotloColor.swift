//
//  MotloColor.swift
//  motlo
//
//  Nötrler artık özel bir palet değil, SwiftUI/UIKit'in sistem renkleri —
//  gri arka plan elle seçilince "yapay" duruyordu, sistem rengi her zaman
//  doğru kontrastla açık/koyu modda çalışır. Tek marka rengi: koyu gri bir
//  vurgu ("tint"), artı durum dili (ok/warn/crit). Faz 0 tasarım sistemi.
//

import SwiftUI
import UIKit

enum MotloColor {
    // Nötrler — sistem renkleri, elle bakım gerektirmez
    static let ink = Color.primary
    static let ink2 = Color.secondary
    static let ink3 = Color(uiColor: .tertiaryLabel)
    static let paper = Color(uiColor: .systemGroupedBackground)
    static let surface = Color(uiColor: .secondarySystemGroupedBackground)
    static let sunken = Color(uiColor: .tertiarySystemGroupedBackground)
    static let line = Color(uiColor: .separator)
    static let lineStrong = Color(uiColor: .opaqueSeparator)

    // Vurgu — plaka mavisi (TR bandındaki #0B3D91 ile aynı)
    static let accent = Color("MotloAccent")
    static let accentInk = Color("MotloAccentInk")
    static let accentSoft = Color("MotloAccentSoft")

    // Durum dili — bkz. Reminder.kind, HTR modülü
    static let ok = Color("MotloOk")
    static let okSoft = Color("MotloOkSoft")
    static let warn = Color("MotloWarn")
    static let warnSoft = Color("MotloWarnSoft")
    static let warnDot = Color("MotloWarnDot")
    static let crit = Color("MotloCrit")
    static let critSoft = Color("MotloCritSoft")
}

/// Bir hatırlatmanın aciliyeti. Renk tek başına anlam taşımaz, metinle birlikte kullanılır.
enum MotloStatus: Hashable {
    case ok
    case warn
    case crit

    var tint: Color {
        switch self {
        case .ok: MotloColor.ok
        case .warn: MotloColor.warn
        case .crit: MotloColor.crit
        }
    }

    var softFill: Color {
        switch self {
        case .ok: MotloColor.okSoft
        case .warn: MotloColor.warnSoft
        case .crit: MotloColor.critSoft
        }
    }

    /// Aciliyet sırası — küçük değer daha acil. Listeleri "en acil önce" sıralamak için.
    var urgency: Int {
        switch self {
        case .crit: 0
        case .warn: 1
        case .ok: 2
        }
    }
}
