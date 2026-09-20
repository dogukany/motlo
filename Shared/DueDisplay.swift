//
//  DueDisplay.swift
//  motlo
//
//  How a reminder reads: what it is called, what it is waiting for, and how far
//  away it is.
//

import Foundation
import MotloDomain

extension ReminderSnapshot {
    /// Insurance reads as its coverage, a one-off as whatever the owner called it.
    var displayTitle: String {
        if kind == .insurance, let coverage { return String(localized: coverage.title) }
        if let title, !title.isEmpty { return title }
        return String(localized: kind.title)
    }
}

extension DueEvaluation {
    var title: String { reminder.displayTitle }

    /// What it is waiting for: a date, a mileage, or both.
    func detail(unit: DistanceUnit) -> String {
        [reminder.dueDate?.short, reminder.targetMileage.map { unit.format($0) }]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    /// How far away it is, by whichever axis is the more urgent one.
    func value(unit: DistanceUnit) -> String {
        if let days = daysLeft, leadsByDate {
            return Self.dateValue(days: days)
        }
        if let distance = distanceLeft {
            return distance <= 0
                ? String(localized: "\(unit.format(-distance)) over")
                : String(localized: "\(unit.format(distance)) left")
        }
        if let days = daysLeft { return Self.dateValue(days: days) }
        return ""
    }

    /// Which of the two axes is the one to show.
    private var leadsByDate: Bool {
        guard let days = daysLeft else { return false }
        guard let distance = distanceLeft else { return true }
        // Compare like with like: a thousand kilometres reads about as urgent as a month.
        return Double(days) <= Double(distance) / 1_000 * 30
    }

    private static func dateValue(days: Int) -> String {
        if days < 0 { return String(localized: "\(-days) days late") }
        if days == 0 { return String(localized: "Today") }
        if days == 1 { return String(localized: "Tomorrow") }
        if days < 45 { return String(localized: "\(days) days") }
        return String(localized: "\(Int((Double(days) / 30.44).rounded())) months")
    }
}
