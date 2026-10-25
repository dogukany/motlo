//
//  NumberText.swift
//  motlo
//
//  Numbers as the owner types them: cleaned to digits and one decimal
//  separator, read back, and written out to edit, never grouped.
//

import Foundation

nonisolated enum NumberText {
    /// Up to hundreds of billions: room for any real amount or reading.
    static let maxWholeDigits = 12

    static var separator: String { Locale.current.decimalSeparator ?? "." }

    /// Digits in any script as ASCII, one separator, no more decimals than allowed.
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

    /// A whole number above zero, or nil: a reading or an interval left blank.
    static func positiveInt(_ text: String) -> Int? {
        Int(text).flatMap { $0 > 0 ? $0 : nil }
    }

    /// A stored number back as text to edit, ungrouped.
    static func text(_ value: Decimal, fractionDigits: Int) -> String {
        clean(value.formatted(.number.grouping(.never).precision(.fractionLength(0...fractionDigits))),
              fractionDigits: fractionDigits)
    }
}
