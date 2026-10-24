//
//  String+Stored.swift
//  motlo
//
//  Typed text as it is stored: trimmed, and nil rather than empty.
//

import Foundation

nonisolated extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }

    var nonEmpty: String? {
        let value = trimmed
        return value.isEmpty ? nil : value
    }
}
