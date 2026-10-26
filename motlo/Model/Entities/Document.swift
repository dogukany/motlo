import Foundation
import SwiftData

/// A paper the car has: its registration, an insurance policy, an inspection,
/// anything else. Only how long it is valid; what was paid for it is a record.
/// Renewing moves the same document on to its next period.
@Model
final class Document {
    var id: UUID = UUID()
    var kindRaw: String = "other"
    /// The owner's name for it ("Kasko", "Full coverage"): how cover splits
    /// into policies differs by country, so motlo doesn't name them.
    var title: String?
    /// The insurer, the inspection station.
    var issuer: String?
    var number: String?
    /// Read and written through `validFrom` and `validUntil` (`StoredDay`).
    private(set) var startDay: Date?
    private(set) var endDay: Date?
    var remindsBeforeExpiry: Bool = false
    var notes: String?
    var createdAt: Date = Date.now

    @Relationship(deleteRule: .nullify)
    var vehicle: Vehicle?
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

/// Generic: no country's papers are built in; "Ruhsat" is a translation.
nonisolated enum DocumentKind: String, CaseIterable, Sendable {
    case registration, insurance, inspection, other

    /// A policy or an inspection: a start and an end, renewed period after period.
    var hasPeriod: Bool { self == .insurance || self == .inspection }
}

extension Document {
    nonisolated var validFrom: Date? {
        get { startDay.map { StoredDay.read($0) } }
        set { startDay = newValue.map { StoredDay.store($0) } }
    }

    nonisolated var validUntil: Date? {
        get { endDay.map { StoredDay.read($0) } }
        set { endDay = newValue.map { StoredDay.store($0) } }
    }

    var kind: DocumentKind {
        get { DocumentKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }

    var canRenew: Bool { validUntil != nil }

    /// In the Garage and as notifications.
    var comesUp: Bool { validUntil != nil && remindsBeforeExpiry }
}
