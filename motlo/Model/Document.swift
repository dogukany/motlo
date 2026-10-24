//
//  Document.swift
//  motlo
//
//  A paper the car has or had: its registration, an insurance policy for one
//  period, an inspection and how long it is valid, or anything else the owner
//  keeps for it. Who issued it and its number, the period it is valid for,
//  whether to be reminded before it runs out, a note and its files (the
//  policy, the report). Nothing about it needs a cost: what was done for it
//  (the inspection passed, the premium paid) is a record linked to it.
//  Anything that runs out can be renewed: a new document for the next period
//  in the same series (for a policy or an inspection, together with the
//  record of what was done), leaving this one as it was. The series is named,
//  not guessed: its periods share `seriesID`, so a second policy, a date put
//  right or a paper of another kind never takes a period's place.
//

import Foundation
import SwiftData

@Model
final class Document {
    var id: UUID = UUID()
    /// The series this is one period of: the first period's `id`, set on every
    /// later one. Unset on a first period, which is its own series.
    var seriesID: UUID?
    var kindRaw: String = "other"
    /// An `InsuranceCoverage` for insurance; unset for the other kinds.
    var subtypeRaw: String?
    /// The owner's own name for it; the only name an `.other` has.
    var title: String?
    /// Who issued it: the insurer, the inspection station.
    var issuer: String?
    var number: String?
    /// Both days are stored at their noon (`Calendar.noon(of:)`).
    var validFrom: Date?
    var validUntil: Date?
    /// Whether motlo sends notifications before `validUntil`. On by default
    /// for insurance and inspections, off for the rest.
    var remindsBeforeExpiry: Bool = false
    var notes: String?
    var createdAt: Date = Date.now

    // The inverse is declared on `Vehicle.documents`.
    @Relationship(deleteRule: .nullify)
    var vehicle: Vehicle?
    /// What was done for it: the inspection passed, the premium paid. The
    /// records stay if it goes.
    @Relationship(deleteRule: .nullify, inverse: \VehicleRecord.document)
    var records: [VehicleRecord]? = []
    @Relationship(deleteRule: .cascade, inverse: \Attachment.document)
    var attachments: [Attachment]? = []

    init(kind: DocumentKind, vehicle: Vehicle) {
        self.id = UUID()
        self.kindRaw = kind.rawValue
        self.vehicle = vehicle
        self.remindsBeforeExpiry = kind == .insurance || kind == .inspection
        self.createdAt = .now
    }
}

/// What a document is. Generic: no country's papers are built in, and local
/// names ("Ruhsat", "Kasko") are translations in the String Catalog.
nonisolated enum DocumentKind: String, CaseIterable, Sendable {
    case registration, insurance, inspection, other
}

/// What an insurance policy covers: the third-party cover the law asks for,
/// comprehensive cover of the car itself, or anything else.
nonisolated enum InsuranceCoverage: String, CaseIterable, Sendable {
    case liability, comprehensive, other
}

extension Document {
    var kind: DocumentKind {
        get { DocumentKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }

    /// Its cover, for insurance only.
    var coverage: InsuranceCoverage? {
        get { kind == .insurance ? InsuranceCoverage(rawValue: subtypeRaw ?? "") ?? .other : nil }
        set { subtypeRaw = newValue?.rawValue }
    }

    /// The record of what was done for this period (the inspection passed,
    /// the premium paid): the first one written down with it.
    var periodRecord: VehicleRecord? {
        (records ?? []).min { $0.createdAt < $1.createdAt }
    }

    /// The series it belongs to.
    var seriesKey: UUID { seriesID ?? id }

    /// A policy or an inspection: a period with a start, an end, and what was
    /// done for it (the premium paid, the inspection passed).
    var hasPeriod: Bool { kind == .insurance || kind == .inspection }

    /// Anything that runs out can be renewed, whatever its kind.
    var canRenew: Bool { validUntil != nil }

    /// What `periodRecord` is written down as.
    var recordKind: RecordKind { kind == .insurance ? .insurance : .inspection }

    /// Whether its end comes up in the Garage: always for insurance and
    /// inspections, for the rest only when the owner asked to be reminded.
    var comesUp: Bool { validUntil != nil && (hasPeriod || remindsBeforeExpiry) }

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
