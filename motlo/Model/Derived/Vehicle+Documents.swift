//
//  Vehicle+Documents.swift
//  motlo
//
//  A car's documents in the order they are shown.
//

import Foundation

extension Vehicle {
    /// The registration first, then insurance, inspection and the rest, each
    /// running out soonest first.
    var sortedDocuments: [Document] {
        (documents ?? []).sorted { lhs, rhs in
            let left = DocumentKind.allCases.firstIndex(of: lhs.kind) ?? 0
            let right = DocumentKind.allCases.firstIndex(of: rhs.kind) ?? 0
            guard left == right else { return left < right }
            return (lhs.validUntil ?? .distantFuture, lhs.createdAt) < (rhs.validUntil ?? .distantFuture, rhs.createdAt)
        }
    }

    /// Whether it has a registration; a car has at most one.
    var hasRegistration: Bool {
        (documents ?? []).contains { $0.kind == .registration }
    }
}
