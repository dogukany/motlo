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

nonisolated enum Quantity {
    /// Stored units per litre, gallon or kilowatt-hour: room for the three
    /// decimals a gallon pump shows.
    static let scale = 1_000

    /// Digits a quantity is typed and shown with.
    static let fractionDigits = 3

    /// The largest quantity a record can hold: a million of any unit.
    static let limit = 1_000_000 * scale

    /// An entered quantity, stored; nil when it is zero or beyond `limit`.
    static func stored(_ quantity: Decimal) -> Int? {
        var scaled = quantity * Decimal(scale)
        var whole = Decimal()
        NSDecimalRound(&whole, &scaled, 0, .plain)
        guard whole > 0, whole <= Decimal(limit) else { return nil }
        return NSDecimalNumber(decimal: whole).intValue
    }

    /// A stored quantity back as a number of its unit.
    static func decimal(_ stored: Int) -> Decimal {
        Decimal(stored) / Decimal(scale)
    }

    /// What one unit cost, in `Amount`'s ten-thousandths: the amount over the quantity.
    static func unitPrice(amount: Int, quantity: Int) -> Int? {
        guard quantity > 0 else { return nil }
        var exact = Decimal(amount) * Decimal(scale) / Decimal(quantity)
        var whole = Decimal()
        NSDecimalRound(&whole, &exact, 0, .plain)
        return NSDecimalNumber(decimal: whole).intValue
    }
}
