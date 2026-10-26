import Foundation

/// Amounts are whole numbers of ten-thousandths of their currency, whatever
/// the currency: ₺4.200,50 is 42_005_000, ¥4.200 is 42_000_000. The scale is
/// fixed, never looked up, so a stored amount means the same on every device
/// and iOS version and sums never drift. How many digits a currency shows comes
/// from the system and is used only to round what is typed and to show it.
nonisolated enum Amount {
    /// Room for every currency's minor unit (three digits for KWD, four for CLF).
    static let scale = 10_000

    /// A trillion of any currency: far beyond any real cost, and small enough
    /// that sums stay inside `Int`.
    static let limit = 1_000_000_000_000 * scale

    /// Rounded to the currency's own digits; 0 beyond `limit`, so a mistyped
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

    static func decimal(_ stored: Int) -> Decimal {
        Decimal(stored) / Decimal(scale)
    }

    /// Stops at the largest `Int` instead of trapping.
    static func add(_ lhs: Int, _ rhs: Int) -> Int {
        let (sum, overflow) = lhs.addingReportingOverflow(rhs)
        return overflow ? (rhs > 0 ? .max : .min) : sum
    }

    /// For typing and showing only, never for storing.
    static func fractionDigits(currency: String) -> Int {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currency
        return formatter.maximumFractionDigits
    }

    static func isWhole(_ stored: Int) -> Bool {
        stored % scale == 0
    }
}
