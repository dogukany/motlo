import Foundation
import SwiftData

extension MotloSchemaV1 {
    /// Something to do by a date: a service, a tax. An inspection is not one: its
    /// document's end is what comes up.
    @Model
    public final class Reminder {
        public var id: UUID = UUID()
        public var kindRaw: String = "other"
        public var name: String?
        /// Read and written through `dueDate` (`StoredDay`).
        public private(set) var dueDay: Date = Date.now
        public var repeatMonths: Int?
        /// When it was last done; a one-off reminder is done while this is set.
        public var completedAt: Date?
        public var notes: String?
        public var createdAt: Date = Date.now

        @Relationship(deleteRule: .nullify)
        public var vehicle: Vehicle?

        public init(kind: ReminderKind, vehicle: Vehicle) {
            self.id = UUID()
            self.kindRaw = kind.rawValue
            self.vehicle = vehicle
            self.createdAt = .now
        }
    }
}

public typealias Reminder = MotloSchemaV1.Reminder

public enum ReminderKind: String, CaseIterable, Sendable {
    case maintenance, tax, other
}

extension Reminder {
    /// Ten years at most: past that a date can't hold the next one.
    public static let maxRepeatMonths = 120

    public var dueDate: Date {
        get { StoredDay.read(dueDay) }
        set { dueDay = StoredDay.store(newValue) }
    }

    public var kind: ReminderKind {
        get { ReminderKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }

    public var repeats: Bool { (repeatMonths ?? 0) > 0 }

    public var isOpen: Bool { repeats || completedAt == nil }

    /// Like Reminders on iOS: a repeating one moves on to its next due day, a
    /// one-off one is done. A wrong next day is fixed by editing it.
    public func complete(now: Date = .now) {
        completedAt = now
        if let next = nextDueDate(now: now) { dueDate = next }
    }

    /// A one-off reminder that wasn't done after all.
    public func reopen() {
        completedAt = nil
    }

    /// Its interval after the day it was due; for one done late, as many
    /// intervals on as it takes to be after today: done today, it isn't due today.
    private func nextDueDate(now: Date) -> Date? {
        guard let months = repeatMonths, months > 0 else { return nil }
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
        var steps = 1
        var next = calendar.date(byAddingMonths: months, keepingMonthEnd: dueDate)
        while next < tomorrow {
            steps += 1
            next = calendar.date(byAddingMonths: months * steps, keepingMonthEnd: dueDate)
        }
        return next
    }
}

// MARK: - Draft

/// A reminder as its form holds it: text as typed, nothing written until
/// `write`. Its kind was picked from the add menu, so the form never asks it.
public struct ReminderDraft {
    public let kind: ReminderKind
    public var name: String
    public var date: Date
    public var repeatMonths: String
    public var notes: String

    private let reminder: Reminder?

    public init(reminder: Reminder?, kind: ReminderKind) {
        self.reminder = reminder
        self.kind = reminder?.kind ?? kind
        name = reminder?.name ?? ""
        date = reminder?.dueDate ?? .now
        repeatMonths = reminder?.repeatMonths.map(String.init) ?? ""
        notes = reminder?.notes ?? ""
    }

    public var months: Int? { NumberText.positiveInt(repeatMonths) }

    public var hasChanges: Bool {
        name != (reminder?.name ?? "") || repeatMonths != (reminder?.repeatMonths.map(String.init) ?? "")
            || notes != (reminder?.notes ?? "")
            || !Calendar.current.isDate(date, inSameDayAs: reminder?.dueDate ?? .now)
    }

    public var monthsFit: Bool { months.map { $0 <= Reminder.maxRepeatMonths } ?? true }

    /// A one-off that is done and now set to repeat is open again, so it
    /// counts towards the free plan as adding one does. Only then is it held:
    /// fixing a done one's name or note never is.
    public func opensPastLimit(canOpenReminder: Bool) -> Bool {
        guard let reminder, !reminder.isOpen, months != nil else { return false }
        return !canOpenReminder
    }

    public func canSave(canOpenReminder: Bool) -> Bool {
        monthsFit && !opensPastLimit(canOpenReminder: canOpenReminder)
    }

    /// Writes to the reminder opened, or to a new one on `vehicle`.
    public func write(for vehicle: Vehicle, in context: ModelContext) {
        let target = reminder ?? Reminder(kind: kind, vehicle: vehicle)
        if reminder == nil { context.insert(target) }
        let wasOpen = target.isOpen
        target.name = name.nonEmpty
        target.dueDate = date
        target.repeatMonths = months
        target.notes = notes.nonEmpty
        // Done before while it repeated: without the repeat it would read as done.
        if wasOpen, !target.isOpen { target.completedAt = nil }
    }
}
