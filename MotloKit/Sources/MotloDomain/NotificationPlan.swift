//
//  NotificationPlan.swift
//  MotloDomain
//
//  When the owner hears about a reminder. Dated reminders become local
//  notifications, including ones a year or more out; distance-based reminders
//  have no date to fire on and are shown in the app instead.
//

import Foundation

/// One notification: everything due on the same vehicle, on the same day, at the
/// same remove, arrives together.
public struct PlannedNotification: Identifiable, Hashable, Sendable {
    public let id: String
    public let vehicleID: UUID
    /// The obligations it speaks for, nearest and oldest first.
    public let obligationIDs: [UUID]
    /// 30, 7, 1 or 0 — 0 being the day itself.
    public let daysBefore: Int
    public let date: Date

    public init(id: String, vehicleID: UUID, obligationIDs: [UUID], daysBefore: Int, date: Date) {
        self.id = id
        self.vehicleID = vehicleID
        self.obligationIDs = obligationIDs
        self.daysBefore = daysBefore
        self.date = date
    }

    /// Until the reminders are gone.
    public var reminderIDs: [UUID] { obligationIDs }
}

public enum NotificationPlan {
    /// How far ahead the owner hears, in days. The first matches `DueCalculator.soonDays`.
    public static let daysBefore = [30, 7, 1, 0]
    /// iOS keeps 64 pending notifications per app, so only the nearest are scheduled.
    public static let limit = 64

    /// Every alert for the given reminders, nearest first. `minutes` is the time of
    /// day, counted from midnight; past moments are skipped, so a reminder whose
    /// date is tomorrow only gets its remaining alerts.
    public static func plan(for reminders: [ReminderSnapshot], now: Date,
                            minutes: Int = 9 * 60, calendar: Calendar = .current,
                            limit: Int = limit) -> [PlannedNotification] {
        var groups: [Key: [UUID]] = [:]
        for reminder in reminders where reminder.isTrackable {
            guard let due = reminder.dueDate else { continue }   // distance-only: nothing to fire on
            for days in daysBefore {
                guard let day = calendar.date(byAdding: .day, value: -days, to: calendar.startOfDay(for: due)),
                      let fire = calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day),
                      fire > now
                else { continue }
                groups[Key(vehicleID: reminder.vehicleID, daysBefore: days, date: fire), default: []].append(reminder.id)
            }
        }
        return groups
            .map { key, ids in
                PlannedNotification(id: key.identifier, vehicleID: key.vehicleID,
                                    obligationIDs: ids, daysBefore: key.daysBefore, date: key.date)
            }
            .sorted { ($0.date, $0.id) < ($1.date, $1.id) }
            .prefix(limit)
            .map { $0 }
    }

    /// Every alert for the vehicles' due items, nearest first. `minutes` is the
    /// time of day, counted from midnight. Moments that have passed are skipped,
    /// so an obligation due tomorrow only gets its remaining alerts.
    public static func plan(for vehicles: [VehicleDueSnapshot], at minutes: Int = 9 * 60, now: Date,
                            calendar: Calendar = .current, limit: Int = limit) -> [PlannedNotification] {
        var groups: [Key: [UUID]] = [:]
        for vehicle in vehicles {
            for item in vehicle.items {
                for days in daysBefore {
                    guard let day = calendar.date(byAdding: .day, value: -days, to: calendar.startOfDay(for: item.date)),
                          let fire = calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day),
                          fire > now
                    else { continue }
                    groups[Key(vehicleID: vehicle.vehicleID, daysBefore: days, date: fire), default: []]
                        .append(item.obligationID)
                }
            }
        }
        return groups
            .map { key, ids in
                PlannedNotification(id: key.identifier, vehicleID: key.vehicleID,
                                    obligationIDs: ids, daysBefore: key.daysBefore, date: key.date)
            }
            .sorted { ($0.date, $0.id) < ($1.date, $1.id) }
            .prefix(limit)
            .map { $0 }
    }

    private struct Key: Hashable {
        let vehicleID: UUID
        let daysBefore: Int
        let date: Date

        var identifier: String { "\(vehicleID.uuidString)-\(daysBefore)-\(Int(date.timeIntervalSinceReferenceDate))" }
    }
}
