import Foundation
import SwiftData

/// Something that happened to a vehicle: fuel, a service, a premium, a tax, a
/// bare reading. Its cost is optional, so an old service can be written down
/// without inventing one.
@Model
final class VehicleRecord {
    var id: UUID = UUID()
    var kindRaw: String = "other"
    /// Read and written through `date` (`StoredDay`).
    private(set) var day: Date = Date.now
    /// In the vehicle's `distanceUnit`.
    var odometer: Int?
    /// In ten-thousandths of the currency chosen in Settings (`Amount`); nil when unknown.
    var amount: Int?
    var notes: String?
    var createdAt: Date = Date.now

    @Relationship(deleteRule: .nullify)
    var vehicle: Vehicle?
    @Relationship(deleteRule: .cascade, inverse: \Attachment.record)
    var attachments: [Attachment]? = []

    init(vehicle: Vehicle, kind: RecordKind, date: Date = .now) {
        self.id = UUID()
        self.vehicle = vehicle
        self.kindRaw = kind.rawValue
        self.date = date
        self.createdAt = .now
    }
}

extension VehicleRecord {
    nonisolated var date: Date {
        get { StoredDay.read(day) }
        set { day = StoredDay.store(newValue) }
    }

    var kind: RecordKind {
        get { RecordKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }
}

/// Generic concepts; local names ("MTV", "Kasko") are String Catalog translations.
nonisolated enum RecordKind: String, CaseIterable, Sendable {
    case fuel, maintenance, repair, inspection, insurance, tax, parking, toll, wash, fine, odometer, other

    /// Everything but a bare reading.
    static let costKinds = allCases.filter { $0 != .odometer }
}

nonisolated extension Array where Element == VehicleRecord {
    /// Only records with a cost count; every amount is in the one currency, so they simply add up.
    var total: Int {
        reduce(0) { sum, record in Amount.add(sum, record.amount ?? 0) }
    }
}

struct RecordMonth {
    let start: Date
    let records: [VehicleRecord]

    /// Nil when nothing in the month has a cost, so readings alone don't read as free.
    var total: Int? {
        records.contains { $0.amount != nil } ? records.total : nil
    }
}

extension Array where Element == VehicleRecord {
    /// Records already newest first, gathered into months in that order.
    func byMonth(calendar: Calendar = .current) -> [RecordMonth] {
        var months: [(start: Date, records: [VehicleRecord])] = []
        for record in self {
            let start = calendar.dateInterval(of: .month, for: record.date)?.start ?? record.date
            if let last = months.indices.last, months[last].start == start {
                months[last].records.append(record)
            } else {
                months.append((start, [record]))
            }
        }
        return months.map { RecordMonth(start: $0.start, records: $0.records) }
    }
}
