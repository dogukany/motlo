//
//  Vehicle+Documents.swift
//  motlo
//
//  A car's documents in the orders they are shown.
//

import Foundation

extension Vehicle {
    /// The registration first, then insurance, inspection and the rest, each
    /// running out soonest first: the documents list.
    var sortedDocuments: [Document] {
        (documents ?? []).sorted { lhs, rhs in
            guard lhs.kind == rhs.kind else { return lhs.kind.order < rhs.kind.order }
            return (lhs.validUntil ?? .distantFuture, lhs.createdAt) < (rhs.validUntil ?? .distantFuture, rhs.createdAt)
        }
    }

    /// Nearest end first, then those with no end in kind order: the Garage's rings.
    var documentsByEnd: [Document] {
        (documents ?? []).sorted { lhs, rhs in
            switch (lhs.validUntil, rhs.validUntil) {
            case let (left?, right?): left < right
            case (.some, nil): true
            case (nil, .some): false
            case (nil, nil): lhs.kind.order < rhs.kind.order
            }
        }
    }

    /// Its papers of this kind that can be renewed, the one ending soonest first.
    func renewable(_ kind: DocumentKind) -> [Document] {
        documentsByEnd.filter { $0.kind == kind && $0.canRenew }
    }

    /// Whether it has a registration; a car has at most one.
    var hasRegistration: Bool {
        (documents ?? []).contains { $0.kind == .registration }
    }
}

private extension DocumentKind {
    nonisolated var order: Int { Self.allCases.firstIndex(of: self) ?? 0 }
}
