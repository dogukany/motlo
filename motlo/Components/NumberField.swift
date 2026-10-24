//
//  NumberField.swift
//  motlo
//
//  A number typed into a form, kept as the text the owner typed and read from
//  it as they type, so Save can tell straight away whether there is one. Only
//  digits and one decimal separator get in; nothing is grouped, so "48500"
//  never comes back as "48.500" and reads wrong in a language that groups
//  with dots.
//

import SwiftUI

struct NumberField: View {
    let title: LocalizedStringKey
    @Binding var text: String
    var fractionDigits = 0
    var prompt: Text?

    var body: some View {
        TextField(title, text: Binding { text } set: {
            text = NumberText.clean($0, fractionDigits: fractionDigits)
        }, prompt: prompt)
        .keyboardType(fractionDigits > 0 ? .decimalPad : .numberPad)
    }
}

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
