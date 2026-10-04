//
//  MinorUnits.swift
//  motlo
//
//  Amounts are stored as whole numbers in the currency's smallest unit (kuruş,
//  cent), so sums never drift. How many digits a currency has comes from the
//  system: 2 for TRY and EUR, 0 for JPY.
//

import Foundation

nonisolated enum MinorUnits {
    /// The largest amount an expense can hold, in minor units: ten trillion of
    /// any two-digit currency. Far beyond any real expense, and small enough that
    /// thousands of them still sum inside `Int`.
    static let limit = 1_000_000_000_000_000

    /// An entered amount in minor units, rounded half away from zero; 0 when it
    /// is beyond `limit`, so a pasted or mistyped figure can't be saved.
    static func from(_ amount: Decimal, fractionDigits: Int) -> Int {
        var scaled = amount * pow(10, fractionDigits)
        var rounded = Decimal()
        NSDecimalRound(&rounded, &scaled, 0, .plain)
        guard abs(rounded) <= Decimal(limit) else { return 0 }
        return NSDecimalNumber(decimal: rounded).intValue
    }

    /// A sum that stops at the largest `Int` instead of trapping.
    static func add(_ lhs: Int, _ rhs: Int) -> Int {
        let (sum, overflow) = lhs.addingReportingOverflow(rhs)
        return overflow ? (rhs > 0 ? .max : .min) : sum
    }

    /// A stored amount back as the number the owner typed.
    static func decimal(_ minor: Int, fractionDigits: Int) -> Decimal {
        Decimal(minor) / pow(10, fractionDigits)
    }

    /// Digits after the decimal point in the currency's own notation.
    static func fractionDigits(currency: String) -> Int {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currency
        return formatter.maximumFractionDigits
    }

    /// True when the amount has nothing after the decimal point: ₺4.200 rather than ₺4.200,50.
    static func isWhole(_ minor: Int, fractionDigits: Int) -> Bool {
        var scale = 1
        for _ in 0..<max(fractionDigits, 0) { scale *= 10 }
        return minor % scale == 0
    }
}
