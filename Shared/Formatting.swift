//
//  Formatting.swift
//  motlo
//
//  Money, distances and dates as the owner reads them, in their locale.
//

import Foundation
import MotloDomain

enum Money {
    /// An amount stored in minor units (kuruş, cent). Whole units by default:
    /// "₺4.200", not "₺4.200,00".
    static func format(_ minor: Int, currency: String, showsFraction: Bool = false) -> String {
        let digits = showsFraction ? fractionDigits(currency) : 0
        return decimal(minor, currency: currency)
            .formatted(.currency(code: currency).precision(.fractionLength(0...digits)))
    }

    /// A stored amount back as the number the owner typed.
    static func decimal(_ minor: Int, currency: String) -> Decimal {
        Decimal(minor) / pow(10, fractionDigits(currency))
    }

    /// An entered amount in minor units.
    static func minor(_ amount: Decimal, currency: String) -> Int {
        var scaled = amount * pow(10, fractionDigits(currency))
        var rounded = Decimal()
        NSDecimalRound(&rounded, &scaled, 0, .plain)
        return NSDecimalNumber(decimal: rounded).intValue
    }

    static func symbol(_ currency: String) -> String {
        formatter(currency).currencySymbol
    }

    private static func fractionDigits(_ currency: String) -> Int {
        formatter(currency).maximumFractionDigits
    }

    private static func formatter(_ currency: String) -> NumberFormatter {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currency
        return formatter
    }
}

extension DistanceUnit {
    var length: UnitLength { self == .miles ? .miles : .kilometers }

    var symbol: String { length.symbol }

    /// A stored distance — always kilometres — as the owner reads it: "48.250 km".
    func format(_ kilometers: Int) -> String {
        Measurement(value: Double(kilometers), unit: UnitLength.kilometers)
            .converted(to: length)
            .formatted(.measurement(width: .abbreviated, usage: .asProvided,
                                    numberFormatStyle: .number.precision(.fractionLength(0))))
    }
}

extension Date {
    /// "7 Eki", with the year when it isn't this year.
    var short: String {
        Calendar.current.isDate(self, equalTo: .now, toGranularity: .year)
            ? formatted(.dateTime.day().month(.abbreviated))
            : formatted(.dateTime.day().month(.abbreviated).year())
    }

    /// "7 Ekim 2026"
    var long: String { formatted(date: .long, time: .omitted) }

    /// "07.10.2026", in the owner's order and separators; set in mono.
    var numeric: String { formatted(.dateTime.day(.twoDigits).month(.twoDigits).year()) }
}
