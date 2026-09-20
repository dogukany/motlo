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
