//
//  DocumentSeries.swift
//  motlo
//
//  A document's place in its series: the other periods that share its
//  `seriesID`, whether a later one has taken over, the ones before it, and
//  the documents of a car that are current.
//

import Foundation

extension Document {
    /// The other periods of its series.
    private var series: [Document] {
        (vehicle?.documents ?? []).filter { $0.id != id && $0.seriesKey == seriesKey }
    }

    /// Whether other periods share its series; its kind is then the series' and stays.
    var hasOtherPeriods: Bool { !series.isEmpty }

    private var start: Date { validFrom ?? createdAt }

    /// Whether a later period has taken over from it.
    var isRenewed: Bool { series.contains { $0.start > start } }

    /// The periods before it, latest first.
    var earlierPeriods: [Document] {
        series.filter { $0.start < start }.sorted { $0.start > $1.start }
    }
}

extension Vehicle {
    /// Its documents no later period has taken over from: the registration
    /// first, then insurance, inspection and the rest, each running out soonest first.
    var currentDocuments: [Document] {
        (documents ?? []).filter { !$0.isRenewed }.sorted { lhs, rhs in
            let left = DocumentKind.allCases.firstIndex(of: lhs.kind) ?? 0
            let right = DocumentKind.allCases.firstIndex(of: rhs.kind) ?? 0
            guard left == right else { return left < right }
            return (lhs.validUntil ?? .distantFuture, lhs.createdAt) < (rhs.validUntil ?? .distantFuture, rhs.createdAt)
        }
    }

    /// Whether it has a registration; renewing one adds a period to it, not a second one.
    var hasRegistration: Bool {
        (documents ?? []).contains { $0.kind == .registration }
    }
}
