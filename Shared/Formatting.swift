//
//  Formatting.swift
//  motlo
//
//  Money, distances and dates as the owner reads them, in their locale.
//

import Foundation
import MotloDomain

enum Money {
    /// An amount stored in minor units: "₺4.200" when whole, "₺4.200,50" when not.
    static func format(_ minor: Int, currency: String) -> String {
        let digits = MinorUnits.fractionDigits(currency: currency)
        let shown = MinorUnits.isWhole(minor, fractionDigits: digits) ? 0 : digits
        return decimal(minor, currency: currency)
            .formatted(.currency(code: currency).precision(.fractionLength(shown)))
    }

    /// Sums in several currencies, largest first: "₺3.110 + €120". Never added together.
    static func format(_ totals: CurrencyTotals, fallback currency: String) -> String {
        guard !totals.isEmpty else { return format(0, currency: currency) }
        return totals
            .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
            .map { format($0.value, currency: $0.key) }
            .joined(separator: " + ")
    }

    /// A stored amount back as the number the owner typed.
    static func decimal(_ minor: Int, currency: String) -> Decimal {
        MinorUnits.decimal(minor, fractionDigits: MinorUnits.fractionDigits(currency: currency))
    }

    /// An entered amount in minor units.
    static func minor(_ amount: Decimal, currency: String) -> Int {
        MinorUnits.from(amount, fractionDigits: MinorUnits.fractionDigits(currency: currency))
    }

    /// "Turkish Lira (TRY)", for picking a vehicle's currency.
    static func name(_ currency: String) -> String {
        let name = Locale.current.localizedString(forCurrencyCode: currency) ?? currency
        return "\(name) (\(currency))"
    }

    /// "₺", "€", "US$".
    static func symbol(_ currency: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currency
        return formatter.currencySymbol
    }
}

/// Readings are stored as typed; the unit only labels them, from the region's
/// measurement system.
enum Distance {
    static var symbol: String {
        Locale.current.measurementSystem == .metric ? UnitLength.kilometers.symbol : UnitLength.miles.symbol
    }

    /// "48.213 km"
    static func format(_ reading: Int) -> String {
        "\(reading.formatted()) \(symbol)"
    }
}

extension Date {
    /// "7 Eki", with the year when it isn't this year.
    var short: String {
        Calendar.current.isDate(self, equalTo: .now, toGranularity: .year)
            ? formatted(.dateTime.day().month(.abbreviated))
            : formatted(.dateTime.day().month(.abbreviated).year())
    }
}
