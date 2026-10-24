//
//  Reminder.swift
//  motlo
//
//  Something to be done for the car by a date, by a reading, or by whichever
//  comes first: its inspection, a tax, a service. It is a job, not a record:
//  it is done, usually by writing down what it cost (an expense that keeps the
//  receipt or the report and points back to it), or simply marked done. A
//  repeating reminder then moves on by its interval; a one-off one is kept as
//  done.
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
    var completedAt: Date?
    var notes: String?
    var createdAt: Date = Date.now

    // The inverse is declared on `Vehicle.reminders`.
    @Relationship(deleteRule: .nullify)
    var vehicle: Vehicle?
    /// The expenses that completed it. They stay if it goes.
    @Relationship(deleteRule: .nullify, inverse: \Expense.reminder)
    var completionExpenses: [Expense]? = []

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

    /// What doing it is written down as.
    var expenseCategory: ExpenseCategory {
        switch kind {
        case .service: .maintenance
        case .tax: .tax
        case .inspection, .other: .other
        }
    }

    /// Marks it done: a repeating one moves on from today and the current
    /// reading, and a limit with no interval to move on by is dropped; a one-off
    /// one is kept as done.
    func complete(on date: Date = .now, odometer: Int?, calendar: Calendar = .current) {
        guard repeats else {
            completedAt = date
            return
        }
        if let months = repeatMonths, months > 0 {
            dueDate = calendar.date(byAdding: .month, value: months, to: calendar.noon(of: date))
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

/// What a reminder is for. Generic: no country's names are built in.
nonisolated enum ReminderKind: String, CaseIterable, Sendable {
    case inspection, tax, service, other
}
