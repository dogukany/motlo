//
//  Reminder.swift
//  motlo
//
//  Something to be done for the car by a date: a service, a tax. It is a job,
//  not a record. It keeps the day it is next due, as it shows. Completing it
//  writes down a record linked back to it (what it cost is optional); a
//  repeating one is then given its next due day in that same form (offered
//  as its interval after the day it was due, changed there if need be), a
//  one-off one is closed. Nothing is worked out behind the owner's back. An
//  inspection is not a reminder: its document's validity end is what comes up.
//

import Foundation
import SwiftData

@Model
final class Reminder {
    var id: UUID = UUID()
    var kindRaw: String = "other"
    /// The owner's own name for it; the only name an `.other` has.
    var name: String?
    /// The day it is next due, at its noon (`Calendar.noon(of:)`).
    var dueDate: Date = Date.now
    /// Every so many months, when it repeats. Above zero when set.
    var repeatMonths: Int?
    /// Set when a one-off reminder is completed; a repeating one never closes.
    var closedAt: Date?
    var notes: String?
    var createdAt: Date = Date.now

    // The inverse is declared on `Vehicle.reminders`.
    @Relationship(deleteRule: .nullify)
    var vehicle: Vehicle?
    /// The records that completed it. They stay if it goes.
    @Relationship(deleteRule: .nullify, inverse: \VehicleRecord.reminder)
    var completionRecords: [VehicleRecord]? = []

    init(kind: ReminderKind, vehicle: Vehicle) {
        self.id = UUID()
        self.kindRaw = kind.rawValue
        self.vehicle = vehicle
        self.createdAt = .now
    }
}

extension Reminder {
    var kind: ReminderKind {
        get { ReminderKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }

    var repeats: Bool { (repeatMonths ?? 0) > 0 }

    var isOpen: Bool { closedAt == nil }

    /// When it was last done: the latest record that completed it.
    var lastCompletedAt: Date? { (completionRecords ?? []).map(\.date).max() }

    /// What completing it is written down as.
    var recordKind: RecordKind {
        switch kind {
        case .maintenance: .maintenance
        case .tax: .tax
        case .other: .other
        }
    }

    /// The next due day the completion form offers: its interval after the day
    /// it was due, and for one done late, as many intervals on as it takes not
    /// to be in the past. Only offered; the owner sees it and can change it.
    func offeredNextDueDate(now: Date = .now) -> Date? {
        guard let months = repeatMonths, months > 0 else { return nil }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        var steps = 1
        var next = calendar.date(byAddingMonths: months, keepingMonthEnd: dueDate)
        while next < today {
            steps += 1
            next = calendar.date(byAddingMonths: months * steps, keepingMonthEnd: dueDate)
        }
        return calendar.noon(of: next)
    }
}

/// What a reminder is for. Generic: no country's names are built in. An
/// inspection is a document with a validity end, not a reminder.
nonisolated enum ReminderKind: String, CaseIterable, Sendable {
    case maintenance, tax, other
}
