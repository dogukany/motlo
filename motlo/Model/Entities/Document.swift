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

    /// What is left of its period, 1 to 0, as the Garage's rings and the
    /// documents list's bars show it; 0 once it has passed, nil with no end.
    /// A period with no start is taken as a year.
    func leftOfPeriod(now: Date = .now) -> Double? {
        guard let end = validUntil else { return nil }
        let start = validFrom ?? Calendar.current.date(byAdding: .year, value: -1, to: end) ?? end
        let total = end.timeIntervalSince(start)
        guard total > 0 else { return 0 }
        return min(1, max(0, end.timeIntervalSince(now) / total))
    }
}
