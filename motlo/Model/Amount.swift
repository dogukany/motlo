//
//  Amount.swift
//  motlo
//
//  Amounts are stored as whole numbers of ten-thousandths of their currency,
//  whatever the currency: ₺4.200,50 is 42_005_000, ¥4.200 is 42_000_000. The
//  scale is fixed and never looked up, so a stored amount means the same on
//  every device and every iOS version, even if the system's idea of how many
//  digits a currency has changes. Sums never drift, and records in one
//  currency always add up. How many digits a currency shows comes from the
//  system, and is used only to round what is typed and to show it.
//

import Foundation

nonisolated enum Amount {
    /// Stored units per unit of currency: room for every currency's minor
    /// unit (three digits for KWD, four for CLF).
    static let scale = 10_000

    /// The largest amount a record can hold: a trillion of any currency. Far
    /// beyond any real cost, and small enough that sums stay inside `Int`.
    static let limit = 1_000_000_000_000 * scale

    /// An entered amount, rounded to the currency's own digits (half away from
    /// zero) and stored; 0 when it is beyond `limit`, so a pasted or mistyped
    /// figure can't be saved.
    static func stored(_ amount: Decimal, currency: String) -> Int {
        var exact = amount
        var rounded = Decimal()
        NSDecimalRound(&rounded, &exact, fractionDigits(currency: currency), .plain)
        var scaled = rounded * Decimal(scale)
        var whole = Decimal()
        NSDecimalRound(&whole, &scaled, 0, .plain)
        guard abs(whole) <= Decimal(limit) else { return 0 }
        return NSDecimalNumber(decimal: whole).intValue
    }

    /// A stored amount back as a number of the currency.
    static func decimal(_ stored: Int) -> Decimal {
        Decimal(stored) / Decimal(scale)
    }

    /// A sum that stops at the largest `Int` instead of trapping.
    static func add(_ lhs: Int, _ rhs: Int) -> Int {
        let (sum, overflow) = lhs.addingReportingOverflow(rhs)
        return overflow ? (rhs > 0 ? .max : .min) : sum
    }

    /// Digits after the decimal point in the currency's own notation: 2 for
    /// TRY and EUR, 0 for JPY. For typing and showing only, never for storing.
    static func fractionDigits(currency: String) -> Int {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currency
        return formatter.maximumFractionDigits
    }

    /// True when the amount is a whole number of the currency: ₺4.200 rather than ₺4.200,50.
    static func isWhole(_ stored: Int) -> Bool {
        stored % scale == 0
    }
}
