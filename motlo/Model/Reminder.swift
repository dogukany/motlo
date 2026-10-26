import Foundation
import SwiftData

/// Something to do by a date: a service, a tax. An inspection is not one: its
/// document's end is what comes up.
@Model
final class Reminder {
    var id: UUID = UUID()
    var kindRaw: String = "other"
    var name: String?
    /// Read and written through `dueDate` (`StoredDay`).
    private(set) var dueDay: Date = Date.now
    var repeatMonths: Int?
    /// When it was last done; a one-off reminder is done while this is set.
    var completedAt: Date?
    var notes: String?
    var createdAt: Date = Date.now

    @Relationship(deleteRule: .nullify)
    var vehicle: Vehicle?

    init(kind: ReminderKind, vehicle: Vehicle) {
        self.id = UUID()
        self.kindRaw = kind.rawValue
        self.vehicle = vehicle
        self.createdAt = .now
    }
}

nonisolated enum ReminderKind: String, CaseIterable, Sendable {
    case maintenance, tax, other
}

extension Reminder {
    nonisolated var dueDate: Date {
        get { StoredDay.read(dueDay) }
        set { dueDay = StoredDay.store(newValue) }
    }

    var kind: ReminderKind {
        get { ReminderKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }

    var repeats: Bool { (repeatMonths ?? 0) > 0 }

    var isOpen: Bool { repeats || completedAt == nil }

    /// Like Reminders on iOS: a repeating one moves on to its next due day, a
    /// one-off one is done. A wrong next day is fixed by editing it.
    func complete(now: Date = .now) {
        completedAt = now
        if let next = nextDueDate(now: now) { dueDate = next }
    }

    /// A one-off reminder that wasn't done after all.
    func reopen() {
        completedAt = nil
    }

    /// Its interval after the day it was due; for one done late, as many
    /// intervals on as it takes not to be in the past.
    func nextDueDate(now: Date = .now) -> Date? {
        guard let months = repeatMonths, months > 0 else { return nil }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        var steps = 1
        var next = calendar.date(byAddingMonths: months, keepingMonthEnd: dueDate)
        while next < today {
            steps += 1
            next = calendar.date(byAddingMonths: months * steps, keepingMonthEnd: dueDate)
        }
        return next
    }
}
