//
//  Text.swift
//  MotloDomain
//
//  Typed text as it is stored: trimmed, and nil rather than empty.
//

import Foundation

extension String {
    public var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }

    public var nonEmpty: String? {
        let value = trimmed
        return value.isEmpty ? nil : value
    }
}
