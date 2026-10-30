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

    /// Nil when nothing usable was typed.
    static func stored(_ text: String, currency: String) -> Int? {
        NumberText.decimal(text).map { Amount.stored($0, currency: currency) }.flatMap { $0 > 0 ? $0 : nil }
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

    /// Digits only, the fraction cut to the currency's digits. A pasted
    /// grouped number keeps its value: of two kinds of mark ("1.250,00",
    /// "1,250.00") the last is the fraction's; marks before groups of three
    /// ("1.250.000", or "1.250" where the fraction takes a comma) only group.
    static func clean(_ text: String, fractionDigits: Int, maxWholeDigits: Int = maxWholeDigits) -> String {
        let marks = text.indices.filter { [".", ",", "٫"].contains(text[$0]) || String(text[$0]) == separator }
        var fractionStart: String.Index?
        if fractionDigits > 0, let last = marks.last {
            let kinds = Set(marks.map { text[$0] })
            if kinds.count > 1 {
                fractionStart = last
            } else if !Self.groupsOfThree(text, after: marks)
                        || marks.count == 1 && String(text[last]) == separator {
                // "1.250" on a phone that writes "1.250,5" is a thousand and more.
                fractionStart = marks.first
            }
        }
        var whole = "", fraction = ""
        for index in text.indices {
            guard let digit = text[index].wholeNumberValue, text[index].isNumber else { continue }
            if let fractionStart, index > fractionStart {
                if fraction.count < fractionDigits { fraction += String(digit) }
            } else if whole.count < maxWholeDigits {
                whole += String(digit)
            }
        }
        return fractionStart == nil ? whole : whole + separator + fraction
    }

    /// "1.250.000": three digits after every mark.
    private static func groupsOfThree(_ text: String, after marks: [String.Index]) -> Bool {
        marks.indices.allSatisfy { position in
            let end = position + 1 < marks.count ? marks[position + 1] : text.endIndex
            return text[text.index(after: marks[position])..<end].filter(\.isNumber).count == 3
        }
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

    /// An amount typed a key at a time on the sheet's own keypad: a separator
    /// first reads as "0,", and no leading zero before more digits ("05" is 5).
    static func appending(_ key: Character, to text: String, fractionDigits: Int) -> String {
        let typed = text.isEmpty && !key.isWholeNumber ? "0" + String(key) : text + String(key)
        let cleaned = clean(typed, fractionDigits: fractionDigits)
        return cleaned.hasPrefix("0") && cleaned.count > 1 && !cleaned.hasPrefix("0" + separator)
            ? String(cleaned.dropFirst()) : cleaned
    }

    /// A whole number typed a digit at a time; no leading zero: an odometer never reads "0123".
    static func appendingDigit(_ key: Character, to text: String, maxDigits: Int) -> String {
        guard key.isWholeNumber, text.count < maxDigits, !(text.isEmpty && key == "0") else { return text }
        return text + String(key)
    }

    /// "2.450,5": the typed whole part grouped as it reads, the fraction as typed.
    static func grouped(_ text: String) -> String {
        let parts = text.components(separatedBy: separator)
        let whole = Int(parts[0]).map { $0.formatted() } ?? "0"
        return parts.count > 1 ? whole + separator + parts[1] : whole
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
