//
//  DueCalculator.swift
//  MotloDomain
//
//  How close each tracked obligation is. Pure: the same obligations on the same
//  day always give the same answer, so the Garage, the add sheet and the
//  notifications never disagree.
//

import Foundation

public enum DueStatus: Int, Comparable, Sendable {
    case overdue, soon, upcoming

    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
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

public enum DueCalculator {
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
