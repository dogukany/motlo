//
//  Document.swift
//  motlo
//
//  A paper the car has: its registration, an insurance policy for one period,
//  an inspection report, or anything else the owner keeps for it. Who issued
//  it and its number, the period it is valid for, whether to be reminded
//  before it runs out, a note and its files. An insurance premium is not kept
//  here but as an insurance expense linked to the document. Renewing adds a
//  new document from the day this one ends and leaves this one as it was, so
//  the history is simply the earlier ones of the same kind.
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
    /// Whether motlo sends notifications before `validUntil`.
    var remindsBeforeExpiry: Bool = true
    var notes: String?
    var createdAt: Date = Date.now

    // The inverse is declared on `Vehicle.documents`.
    @Relationship(deleteRule: .nullify)
    var vehicle: Vehicle?
    /// What it cost, such as an insurance premium. The expenses stay if it goes.
    @Relationship(deleteRule: .nullify, inverse: \Expense.document)
    var expenses: [Expense]? = []
    @Relationship(deleteRule: .cascade, inverse: \Attachment.document)
    var attachments: [Attachment]? = []

    init(kind: DocumentKind, vehicle: Vehicle) {
        self.id = UUID()
        self.kindRaw = kind.rawValue
        self.vehicle = vehicle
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

    /// The premium: the first insurance expense written down with it.
    var premium: Expense? {
        (expenses ?? []).filter { $0.category == .insurance }.min { $0.createdAt < $1.createdAt }
    }

    /// Insurance and inspections come period after period; the other kinds are
    /// one paper each.
    var isRenewable: Bool { kind == .insurance || kind == .inspection }

    /// The other periods of the same thing: the same kind, and for insurance
    /// the same cover.
    private var series: [Document] {
        guard isRenewable else { return [] }
        return (vehicle?.documents ?? []).filter { $0.id != id && $0.kindRaw == kindRaw && $0.subtypeRaw == subtypeRaw }
    }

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

    var hasRegistration: Bool {
        (documents ?? []).contains { $0.kind == .registration }
    }
}
