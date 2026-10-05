//
//  KeypadEntry.swift
//  motlo
//
//  A number typed on motlo's own keypad, kept as the digits pressed rather than
//  parsed back from text: no locale can misread "1.640" as 1,64. Shown grouped,
//  in the owner's notation.
//

import Foundation

nonisolated struct KeypadEntry: Equatable {
    enum Key: Hashable {
        case digit(Int)
        case separator
        case delete
    }

    /// How many digits may follow the separator; 0 for whole numbers.
    let fractionDigits: Int
    let maxWholeDigits: Int
    /// The digits before the separator, without leading zeros.
    private(set) var whole = ""
    /// The digits after it; nil until the separator is pressed.
    private(set) var fraction: String?

    init(fractionDigits: Int, maxWholeDigits: Int) {
        self.fractionDigits = max(fractionDigits, 0)
        self.maxWholeDigits = maxWholeDigits
    }

    /// An entry holding a stored value, as if it had been typed.
    init(_ value: Decimal, fractionDigits: Int, maxWholeDigits: Int) {
        self.init(fractionDigits: fractionDigits, maxWholeDigits: maxWholeDigits)
        guard value > 0 else { return }
        let parts = NSDecimalNumber(decimal: value).stringValue.split(separator: ".", maxSplits: 1)
        whole = String(parts[0].prefix(maxWholeDigits))
        if parts.count > 1, self.fractionDigits > 0 {
            let typed = parts[1].prefix(self.fractionDigits)
            fraction = typed + String(repeating: "0", count: self.fractionDigits - typed.count)
        }
    }

    var isEmpty: Bool { whole.isEmpty && fraction == nil }

    var value: Decimal {
        Decimal(string: "\(whole.isEmpty ? "0" : whole).\(fraction ?? "")", locale: Locale(identifier: "en_US_POSIX")) ?? 0
    }

    mutating func press(_ key: Key) {
        switch key {
        case let .digit(digit):
            if let typed = fraction {
                if typed.count < fractionDigits { fraction = typed + "\(digit)" }
            } else if whole == "0" {
                whole = "\(digit)"
            } else if whole.count < maxWholeDigits {
                whole += "\(digit)"
            }
        case .separator:
            guard fractionDigits > 0, fraction == nil else { return }
            if whole.isEmpty { whole = "0" }
            fraction = ""
        case .delete:
            if let typed = fraction {
                fraction = typed.isEmpty ? nil : String(typed.dropLast())
            } else if !whole.isEmpty {
                whole.removeLast()
            }
        }
    }

    mutating func clear() {
        whole = ""
        fraction = nil
    }

    /// "1.640", "1.640,5" while typing, "0" when empty.
    func formatted(locale: Locale = .current) -> String {
        let grouped = (Int(whole) ?? 0).formatted(.number.locale(locale))
        guard let fraction else { return grouped }
        return grouped + (locale.decimalSeparator ?? ".") + fraction
    }
}
