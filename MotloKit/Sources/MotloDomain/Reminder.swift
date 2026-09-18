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

    /// 30, 7 and 1 days before the item's date at the owner's time of day, 9:00 unless
    /// they changed it; only those still ahead. Overdue items get none, the Garage
    /// already shows them.
    public func reminders(now: Date, hour: Int = 9, minute: Int = 0, calendar: Calendar = .current) -> [Reminder] {
        guard status != .overdue, let due = effectiveDate else { return [] }
        return Self.reminderDays.compactMap { days in
            guard let day = calendar.date(byAdding: .day, value: -days, to: calendar.startOfDay(for: due)),
                  let date = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day),
                  date > now
            else { return nil }
            return Reminder(vehicleID: vehicleID, subject: subject, daysBefore: days,
                            isEstimate: trigger == .distance, date: date)
        }
    }
}
