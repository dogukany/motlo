//
//  MinorUnits.swift
//  MotloDomain
//
//  Amounts are stored as whole numbers in the currency's smallest unit (kuruş,
//  cent), so sums never drift. How many digits a currency has comes from the
//  system: 2 for TRY and EUR, 0 for JPY.
//

import Foundation

public enum MinorUnits {
    /// An entered amount in minor units, rounded half away from zero.
    public static func from(_ amount: Decimal, fractionDigits: Int) -> Int {
        var scaled = amount * pow(10, fractionDigits)
        var rounded = Decimal()
        NSDecimalRound(&rounded, &scaled, 0, .plain)
        return NSDecimalNumber(decimal: rounded).intValue
    }

    /// A stored amount back as the number the owner typed.
    public static func decimal(_ minor: Int, fractionDigits: Int) -> Decimal {
        Decimal(minor) / pow(10, fractionDigits)
    }

    /// Digits after the decimal point in the currency's own notation.
    public static func fractionDigits(currency: String) -> Int {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currency
        return formatter.maximumFractionDigits
    }

    /// True when the amount has nothing after the decimal point: ₺4.200 rather than ₺4.200,50.
    public static func isWhole(_ minor: Int, fractionDigits: Int) -> Bool {
        var scale = 1
        for _ in 0..<max(fractionDigits, 0) { scale *= 10 }
        return minor % scale == 0
    }
}
