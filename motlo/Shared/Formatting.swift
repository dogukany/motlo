//
//  Formatting.swift
//  motlo
//
//  Money, distances and dates as the owner reads them, in their locale. Every
//  amount is in the one currency chosen in Settings; changing it changes only
//  the symbol shown, never a stored amount.
//

import Foundation

enum Money {
    /// The `UserDefaults` key of the currency chosen in Settings.
    static let currencyKey = PreferenceKey.currency

    /// What the currency starts as: whatever the owner's region spends.
    static var localCurrency: String {
        Locale.current.currency?.identifier ?? "USD"
    }

    /// A stored amount (`Amount`): "₺4.200" when whole, "₺4.200,50" when not.
    static func format(_ amount: Int, currency: String) -> String {
        let shown = Amount.isWhole(amount) ? 0 : Amount.fractionDigits(currency: currency)
        return Amount.decimal(amount)
            .formatted(.currency(code: currency).precision(.fractionLength(shown)))
    }

    /// A stored amount as the text it is edited in.
    static func text(_ amount: Int, currency: String) -> String {
        NumberText.text(Amount.decimal(amount), fractionDigits: Amount.fractionDigits(currency: currency))
    }

    /// What the owner typed, stored; 0 when nothing usable was typed.
    static func stored(_ text: String, currency: String) -> Int {
        NumberText.decimal(text).map { Amount.stored($0, currency: currency) } ?? 0
    }

    /// What one litre, gallon or kilowatt-hour cost: "₺44,50 / L", with one
    /// more digit than the currency's own, as pumps show.
    static func unitPrice(amount: Int, quantity: Int, unit: QuantityUnit, currency: String) -> String? {
        guard let price = Quantity.unitPrice(amount: amount, quantity: quantity) else { return nil }
        let digits = Amount.fractionDigits(currency: currency)
        let shown = Amount.decimal(price).formatted(.currency(code: currency).precision(.fractionLength(digits...digits + 1)))
        return "\(shown) / \(unit.symbol)"
    }

    /// "Turkish Lira (TRY)", for picking the currency.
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

/// Fuel and charge are stored as typed; the unit only labels them.
extension QuantityUnit {
    var symbol: String {
        switch self {
        case .liters: "L"
        case .usGallons, .imperialGallons: "gal"
        case .kilowattHours: "kWh"
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .liters: "Liters"
        case .usGallons: "US Gallons"
        case .imperialGallons: "Imperial Gallons"
        case .kilowattHours: "Kilowatt-hours"
        }
    }

    /// "Full Tank", or for a charge "Full Charge".
    var fullTitle: LocalizedStringResource {
        self == .kilowattHours ? "Full Charge" : "Full Tank"
    }

    /// "42,35 L", "12.345 gal".
    func format(_ stored: Int) -> String {
        let shown = Quantity.decimal(stored).formatted(.number.precision(.fractionLength(0...Quantity.fractionDigits)))
        return "\(shown) \(symbol)"
    }
}
