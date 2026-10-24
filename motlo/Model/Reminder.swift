//
//  Reminder.swift
//  motlo
//
//  Something to be done for the car by a date, by a reading, or by whichever
//  comes first: a service, a tax. It is a job, not a record: completing it
//  always writes down a record of what was done (what it cost is optional),
//  linked back to it. A repeating reminder then moves on by its interval:
//  a tax on its own calendar, from the day it was due however early it was
//  paid; anything else from the day and reading it was done. A one-off one is
//  closed. An inspection is not a reminder: its document's
//  validity end is what comes up.
//

import Foundation
import SwiftData

@Model
final class Reminder {
    var id: UUID = UUID()
    var kindRaw: String = "other"
    /// The owner's own name for it; the only name an `.other` has.
    var name: String?
    /// Stored at its noon (`Calendar.noon(of:)`).
    var dueDate: Date?
    var dueOdometer: Int?
    /// When it repeats: every so many months, every so many km or miles, or
    /// both. Above zero when set.
    var repeatMonths: Int?
    var repeatDistance: Int?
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

    var repeats: Bool { (repeatMonths ?? 0) > 0 || (repeatDistance ?? 0) > 0 }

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

    /// Whether it comes back on fixed dates (a tax), rather than counting from
    /// the day it was last done (a service).
    var keepsCalendar: Bool { kind == .tax }

    /// Marks it done on `date`: a repeating one moves on by its interval, from
    /// the day it was due if it keeps a calendar, otherwise from that day and the
    /// reading; a limit with no interval to move on by is dropped. A one-off one
    /// is closed.
    func complete(on date: Date = .now, odometer: Int?, calendar: Calendar = .current) {
        guard repeats else {
            closedAt = date
            return
        }
        if let months = repeatMonths, months > 0 {
            if keepsCalendar, let dueDate {
                self.dueDate = calendar.noon(of: calendar.date(byAddingMonths: months, keepingMonthEnd: dueDate))
            } else {
                dueDate = calendar.date(byAdding: .month, value: months, to: calendar.noon(of: date))
            }
        } else {
            dueDate = nil
        }
        if let distance = repeatDistance, distance > 0 {
            dueOdometer = (odometer ?? dueOdometer ?? 0) + distance
        } else {
            dueOdometer = nil
        }
    }
}

/// What a reminder is for. Generic: no country's names are built in. An
/// inspection is a document with a validity end, not a reminder.
nonisolated enum ReminderKind: String, CaseIterable, Sendable {
    case maintenance, tax, other
}
