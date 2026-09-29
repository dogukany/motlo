import Foundation
import MotloDomain

/// Dates from strings in a fixed time zone, and the values the calculations read.
enum Fixture {
    static let calendar = calendar(in: "Europe/Istanbul")

    static func calendar(in zone: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    static func date(_ string: String, in calendar: Calendar = Fixture.calendar) -> Date {
        let parts = string.split(separator: "-").compactMap { Int($0) }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))!
    }

    static func day(_ date: Date?, in calendar: Calendar = Fixture.calendar) -> String? {
        date.map { calendar.dateComponents([.year, .month, .day], from: $0) }
            .map { String(format: "%04d-%02d-%02d", $0.year!, $0.month!, $0.day!) }
    }

    static let vehicleID = UUID()

    static func reminder(_ kind: ReminderKind = .inspection, coverage: InsuranceCoverage? = nil,
                         due: String? = nil, target: Int? = nil, done: Bool = false) -> ReminderSnapshot {
        ReminderSnapshot(id: UUID(), vehicleID: vehicleID, kind: kind, coverage: coverage,
                         dueDate: due.map { date($0) }, targetMileage: target, isDone: done)
    }

    static func renewal(_ start: String, _ end: String, provider: String? = nil) -> RenewalSnapshot {
        RenewalSnapshot(date: date(start), validUntil: date(end), providerName: provider)
    }

    static func obligation(_ category: ObligationCategory = .inspection, setup: String? = nil,
                           renewals: [RenewalSnapshot] = [], tracked: Bool = true,
                           created: String = "2025-01-01", vehicle: UUID = vehicleID) -> ObligationSnapshot {
        ObligationSnapshot(id: UUID(), vehicleID: vehicle, category: category, isTracked: tracked,
                           createdAt: date(created), setupDueDate: setup.map { date($0) }, renewals: renewals)
    }
}
