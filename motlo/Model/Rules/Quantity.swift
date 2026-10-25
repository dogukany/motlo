//
//  Quantity.swift
//  motlo
//
//  Fuel and charge are stored as whole numbers of thousandths of their unit:
//  42,35 L is 42_350, 12.345 gal is 12_345. Like `Amount`, the scale is fixed,
//  so a stored quantity means the same everywhere and never drifts.
//

import Foundation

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
