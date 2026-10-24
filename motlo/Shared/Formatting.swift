//
//  Formatting.swift
//  motlo
//
//  Money, distances and dates as the owner reads them, in their locale.
//

import Foundation

enum Money {
    /// A stored amount (`Amount`): "₺4.200" when whole, "₺4.200,50" when not.
    static func format(_ amount: Int, currency: String) -> String {
        let shown = Amount.isWhole(amount) ? 0 : Amount.fractionDigits(currency: currency)
        return Amount.decimal(amount)
            .formatted(.currency(code: currency).precision(.fractionLength(shown)))
    }

    /// Sums in several currencies, largest first: "₺3.110 + €120". Never added together.
    static func format(_ totals: [String: Int], fallback currency: String) -> String {
        guard !totals.isEmpty else { return format(0, currency: currency) }
        return totals
            .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
            .map { format($0.value, currency: $0.key) }
            .joined(separator: " + ")
    }

    /// A stored amount as the text it is edited in.
    static func text(_ amount: Int, currency: String) -> String {
        NumberText.text(Amount.decimal(amount), fractionDigits: Amount.fractionDigits(currency: currency))
    }

    /// What the owner typed, stored; 0 when nothing usable was typed.
    static func stored(_ text: String, currency: String) -> Int {
        NumberText.decimal(text).map { Amount.stored($0, currency: currency) } ?? 0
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

/// Readings are stored as typed; the vehicle's unit only labels them.
extension DistanceUnit {
    var symbol: String {
        switch self {
        case .kilometers: UnitLength.kilometers.symbol
        case .miles: UnitLength.miles.symbol
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .kilometers: "Kilometers"
        case .miles: "Miles"
        }
    }

    /// "48.213 km"
    func format(_ reading: Int) -> String {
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
