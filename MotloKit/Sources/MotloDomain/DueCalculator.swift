//
//  DueCalculator.swift
//  MotloDomain
//
//  How close a reminder is, by date and by distance. Pure: the same reminders
//  and the same mileage always give the same answer, so the Garage, the
//  reminder list and the notifications never disagree.
//

import Foundation

public enum DueStatus: Int, Comparable, Sendable {
    case overdue, soon, upcoming

    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// A reminder measured against today and the latest mileage.
public struct DueEvaluation: Identifiable, Hashable, Sendable {
    public let reminder: ReminderSnapshot
    public let status: DueStatus
    /// Days until the due date; negative once it has passed. nil without a date.
    public let daysLeft: Int?
    /// Distance to the target; negative once passed. nil without a target or a known mileage.
    public let distanceLeft: Int?

    public var id: UUID { reminder.id }
    public var vehicleID: UUID { reminder.vehicleID }
    public var isOverdue: Bool { status == .overdue }
}

public struct DueCalculator: Sendable {
    /// Within this many days a reminder becomes `soon`. Matches the first notification.
    public var soonDays: Int
    /// Within this distance of its target a reminder becomes `soon`.
    public var soonDistance: Int
    public var calendar: Calendar

    public init(calendar: Calendar = .current, soonDays: Int = 30, soonDistance: Int = 1_000) {
        self.calendar = calendar
        self.soonDays = soonDays
        self.soonDistance = soonDistance
    }

    /// nil when the reminder is done or tracks nothing.
    public func evaluate(_ reminder: ReminderSnapshot, mileage: Int?, now: Date) -> DueEvaluation? {
        guard reminder.isTrackable else { return nil }
        let daysLeft = reminder.dueDate.map { due in
            calendar.dateComponents([.day], from: calendar.startOfDay(for: now),
                                    to: calendar.startOfDay(for: due)).day ?? 0
        }
        var distanceLeft: Int?
        if let target = reminder.targetMileage, let mileage { distanceLeft = target - mileage }

        // Whichever axis is more urgent decides; a reminder with both is due as
        // soon as either one is.
        let statuses = [daysLeft.map(status(days:)), distanceLeft.map(status(distance:))].compactMap { $0 }
        return DueEvaluation(reminder: reminder, status: statuses.min() ?? .upcoming,
                             daysLeft: daysLeft, distanceLeft: distanceLeft)
    }

    /// Every trackable reminder, the most urgent first.
    public func evaluate(_ reminders: [ReminderSnapshot], mileage: Int?, now: Date) -> [DueEvaluation] {
        reminders
            .compactMap { evaluate($0, mileage: mileage, now: now) }
            .sorted { lhs, rhs in
                if lhs.status != rhs.status { return lhs.status < rhs.status }
                return sortKey(lhs) < sortKey(rhs)
            }
    }

    private func status(days: Int) -> DueStatus {
        if days < 0 { return .overdue }
        return days <= soonDays ? .soon : .upcoming
    }

    private func status(distance: Int) -> DueStatus {
        if distance <= 0 { return .overdue }
        return distance <= soonDistance ? .soon : .upcoming
    }

    /// Dated reminders sort by their date; distance-only ones by how far off they are,
    /// scaled so a whole `soonDistance` reads like a month.
    private func sortKey(_ evaluation: DueEvaluation) -> Double {
        if let days = evaluation.daysLeft { return Double(days) }
        guard let distance = evaluation.distanceLeft else { return .greatestFiniteMagnitude }
        return Double(distance) / Double(soonDistance) * 30
    }
}

/// How far away a date is, in the words the owner reads.
public enum Remaining: Hashable, Sendable {
    case overdue(days: Int)
    case today
    case tomorrow
    case days(Int)
    case months(Int)
}

/// A tracked obligation measured against today.
public struct DueItem: Identifiable, Hashable, Sendable {
    public let obligationID: UUID
    public let vehicleID: UUID
    public let date: Date
    /// Where the current period began: the renewal that set the date, or a year
    /// before a date given at setup.
    public let periodStart: Date
    /// Negative once the date has passed.
    public let daysLeft: Int
    public let status: DueStatus
    /// How much of the period has gone by, 0…1.
    public let elapsed: Double
    public let remaining: Remaining

    public var id: UUID { obligationID }
}

extension DueCalculator {
    /// Within this many days an obligation is `soon`. Matches the first notification.
    public static let soonWithin = 30

    /// nil when it is not tracked or has no date yet.
    public static func item(for obligation: ObligationSnapshot, now: Date,
                            calendar: Calendar = .current) -> DueItem? {
        guard obligation.isTracked, let due = obligation.dueDate else { return nil }
        let today = calendar.startOfDay(for: now)
        let end = calendar.startOfDay(for: due)
        let start = calendar.startOfDay(for: obligation.currentRenewal?.date
            ?? calendar.date(byAdding: .year, value: -1, to: due) ?? due)
        let daysLeft = calendar.dateComponents([.day], from: today, to: end).day ?? 0
        return DueItem(obligationID: obligation.id, vehicleID: obligation.vehicleID, date: due,
                       periodStart: start, daysLeft: daysLeft, status: status(daysLeft: daysLeft),
                       elapsed: elapsed(from: start, to: end, now: today),
                       remaining: remaining(daysLeft: daysLeft, from: today, to: end, calendar: calendar))
    }

    /// Every tracked obligation with a date, nearest first; on the same day, the
    /// one tracked first.
    public static func items(for obligations: [ObligationSnapshot], now: Date,
                             calendar: Calendar = .current) -> [DueItem] {
        obligations
            .compactMap { obligation in
                item(for: obligation, now: now, calendar: calendar).map { (obligation.createdAt, $0) }
            }
            .sorted { lhs, rhs in
                let left = calendar.startOfDay(for: lhs.1.date)
                let right = calendar.startOfDay(for: rhs.1.date)
                return left != right ? left < right : lhs.0 < rhs.0
            }
            .map(\.1)
    }

    private static func status(daysLeft: Int) -> DueStatus {
        if daysLeft < 0 { return .overdue }
        return daysLeft <= soonWithin ? .soon : .upcoming
    }

    private static func remaining(daysLeft: Int, from today: Date, to end: Date,
                                  calendar: Calendar) -> Remaining {
        switch daysLeft {
        case ..<0: return .overdue(days: -daysLeft)
        case 0: return .today
        case 1: return .tomorrow
        case 2...soonWithin: return .days(daysLeft)
        default:
            let months = calendar.dateComponents([.month], from: today, to: end).month ?? 1
            return .months(max(1, months))
        }
    }

    private static func elapsed(from start: Date, to end: Date, now: Date) -> Double {
        let total = end.timeIntervalSince(start)
        guard total > 0 else { return 1 }
        return min(max(now.timeIntervalSince(start) / total, 0), 1)
    }
}
