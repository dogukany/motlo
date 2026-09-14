//
//  MotloColor.swift
//  motlo
//
//  Renk paleti: "Çelik Mavisi" — Rozet'in grafit nötrleri + daha açık,
//  canlı bir mavi vurgu. Faz 0 tasarım sistemi.
//

import SwiftUI

enum MotloColor {
    // Nötrler
    static let ink = Color("MotloInk")
    static let ink2 = Color("MotloInk2")
    static let ink3 = Color("MotloInk3")
    static let paper = Color("MotloPaper")
    static let surface = Color("MotloSurface")
    static let sunken = Color("MotloSunken")
    static let line = Color("MotloLine")
    static let lineStrong = Color("MotloLineStrong")

    // Vurgu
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
