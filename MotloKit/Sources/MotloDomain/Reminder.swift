//
//  Reminder.swift
//  MotloDomain
//
//  When the owner is notified about a due item. The app turns these into local
//  notifications; the rule lives here so it is tested.
//

import Foundation

public struct Reminder: Hashable, Sendable {
    public let vehicleID: UUID
    public let subject: DueSubject
    /// 30, 7 or 1.
    public let daysBefore: Int
    /// The item is due by distance and its date is estimated from the daily average.
    public let isEstimate: Bool
    public let date: Date
}

extension DueItem {
    /// The first one matches `DueCalculator.soonDays`, when the item moves to "Due soon".
    public static let reminderDays = [30, 7, 1]

    /// At 9 in the morning, 30, 7 and 1 days before the item's date; only those still ahead.
    /// Overdue items get none, the Garage already shows them.
    public func reminders(now: Date, calendar: Calendar = .current) -> [Reminder] {
        guard status != .overdue, let due = effectiveDate else { return [] }
        return Self.reminderDays.compactMap { days in
            guard let day = calendar.date(byAdding: .day, value: -days, to: calendar.startOfDay(for: due)),
                  let date = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: day),
                  date > now
            else { return nil }
            return Reminder(vehicleID: vehicleID, subject: subject, daysBefore: days,
                            isEstimate: trigger == .distance, date: date)
        }
    }
}
