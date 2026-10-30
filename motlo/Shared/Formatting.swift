import Foundation

/// Every amount is in the one currency chosen in Settings; changing it changes
/// only the symbol shown, never a stored amount.
enum Money {
    static var localCurrency: String {
        Locale.current.currency?.identifier ?? "USD"
    }

    /// "₺4.200" when whole, "₺4.200,50" when not.
    static func format(_ amount: Int, currency: String) -> String {
        let shown = Amount.isWhole(amount) ? 0 : Amount.fractionDigits(currency: currency)
        return Amount.decimal(amount)
            .formatted(.currency(code: currency).precision(.fractionLength(shown)))
    }

    /// As the text it is edited in.
    static func text(_ amount: Int, currency: String) -> String {
        NumberText.text(Amount.decimal(amount), fractionDigits: Amount.fractionDigits(currency: currency))
    }

    /// 0 when nothing usable was typed.
    static func stored(_ text: String, currency: String) -> Int {
        NumberText.decimal(text).map { Amount.stored($0, currency: currency) } ?? 0
    }

    /// "Turkish Lira (TRY)".
    static func name(_ currency: String) -> String {
        let name = Locale.current.localizedString(forCurrencyCode: currency) ?? currency
        return "\(name) (\(currency))"
    }

    static func symbol(_ currency: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currency
        return formatter.currencySymbol
    }
}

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

    /// A trip's "128,4 km": a tenth while short, whole once it isn't.
    func format(distance: Double) -> String {
        "\(distance.formatted(.number.precision(.fractionLength(distance < 100 ? 1 : 0)))) \(symbol)"
    }

    /// "km/h", set smaller beside a large speed.
    var speedSymbol: String {
        let formatter = MeasurementFormatter()
        formatter.unitStyle = .short
        return formatter.string(from: self == .kilometers ? UnitSpeed.kilometersPerHour : UnitSpeed.milesPerHour)
    }

    /// "57 km/h"
    func format(speed: Double) -> String {
        let unit: UnitSpeed = self == .kilometers ? .kilometersPerHour : .milesPerHour
        return Measurement(value: speed, unit: unit)
            .formatted(.measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0))))
    }
}

extension TimeInterval {
    /// "2 hr 14 min"
    var drivingTime: String {
        Duration.seconds(self).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }
}

extension Date {
    /// "7 Eki", with the year when it isn't this year.
    var short: String {
        Calendar.current.isDate(self, equalTo: .now, toGranularity: .year)
            ? formatted(.dateTime.day().month(.abbreviated))
            : formatted(.dateTime.day().month(.abbreviated).year())
    }

    /// "Today", "Yesterday", or the day itself: a day as a title.
    var dayTitle: String {
        let calendar = Calendar.current
        if calendar.isDateInToday(self) { return String(localized: "Today") }
        if calendar.isDateInYesterday(self) { return String(localized: "Yesterday") }
        if calendar.isDate(self, equalTo: .now, toGranularity: .year) { return formatted(.dateTime.day().month(.wide)) }
        return formatted(.dateTime.day().month(.wide).year())
    }
}

/// Numbers as typed: digits in any script and one decimal separator, never
/// grouped, since "48.500" reads back wrong where a dot groups thousands.
nonisolated enum NumberText {
    /// Up to hundreds of billions.
    static let maxWholeDigits = 12

    static var separator: String { Locale.current.decimalSeparator ?? "." }

    static func clean(_ text: String, fractionDigits: Int) -> String {
        var whole = "", fraction = ""
        var separated = false
        for character in text {
            if let digit = character.wholeNumberValue, character.isNumber {
                if separated {
                    if fraction.count < fractionDigits { fraction += String(digit) }
                } else if whole.count < maxWholeDigits {
                    whole += String(digit)
                }
            } else if fractionDigits > 0, !separated, [".", ",", "٫"].contains(character) || String(character) == separator {
                separated = true
            }
        }
        return separated ? whole + separator + fraction : whole
    }

    static func decimal(_ text: String) -> Decimal? {
        guard !text.isEmpty else { return nil }
        return Decimal(string: text.replacingOccurrences(of: separator, with: "."), locale: Locale(identifier: "en_US_POSIX"))
    }

    /// Nil for blank or zero: a reading or an interval left out.
    static func positiveInt(_ text: String) -> Int? {
        Int(text).flatMap { $0 > 0 ? $0 : nil }
    }

    static func text(_ value: Decimal, fractionDigits: Int) -> String {
        clean(value.formatted(.number.grouping(.never).precision(.fractionLength(0...fractionDigits))),
              fractionDigits: fractionDigits)
    }
}

/// Typed text as it is stored: trimmed, and nil rather than empty.
nonisolated extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }

    var nonEmpty: String? {
        let value = trimmed
        return value.isEmpty ? nil : value
    }
}
