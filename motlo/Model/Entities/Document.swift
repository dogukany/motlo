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
//  Anything that runs out can be renewed: the same document moves on to its
//  next period, the new dates written over the old ones. What was paid for
//  each period stays in its records, so they are its history.
//

import Foundation
import SwiftData

@Model
final class Document {
    var id: UUID = UUID()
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
    /// Whether its end comes up: in the Garage and as notifications before
    /// `validUntil`. On by default for insurance and inspections, off for the rest.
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
        self.remindsBeforeExpiry = kind.hasPeriod
        self.createdAt = .now
    }
}

/// What a document is, picked once from the add menu and kept: the
/// registration (a car has at most one), an insurance policy, an inspection,
/// any other paper. Generic: no country's papers are built in, and local
/// names ("Ruhsat") are translations in the String Catalog.
nonisolated enum DocumentKind: String, CaseIterable, Sendable {
    case registration, insurance, inspection, other

    var isInsurance: Bool { self == .insurance }

    /// A policy or an inspection: a period with a start and an end, and what
    /// was paid or done for it.
    var hasPeriod: Bool { self == .insurance || self == .inspection }
}

/// What an insurance policy covers: the third-party cover the law asks for
/// ("Trafik sigortası"), comprehensive cover of the car itself ("Kasko"), or
/// anything else. The local names are only translations.
nonisolated enum InsuranceCoverage: String, CaseIterable, Sendable {
    case liability, comprehensive, other
}

extension Document {
    var kind: DocumentKind {
        get { DocumentKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }

    /// Its cover, for insurance only; none for a policy the owner names
    /// themselves ("Kasko", "Full coverage"), as every new one is.
    var coverage: InsuranceCoverage? {
        get { kind == .insurance ? subtypeRaw.flatMap(InsuranceCoverage.init) : nil }
        set { subtypeRaw = newValue?.rawValue }
    }

    /// Anything that runs out can be renewed, whatever its kind.
    var canRenew: Bool { validUntil != nil }

    /// What a period's record is written down as: the premium paid, the inspection passed.
    var recordKind: RecordKind { kind.isInsurance ? .insurance : .inspection }

    /// Whether its end comes up, in the Garage and as notifications: when it
    /// has one and the owner asked to be reminded of it.
    var comesUp: Bool { validUntil != nil && remindsBeforeExpiry }
}
