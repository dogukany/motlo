//
//  Upcoming.swift
//  motlo
//
//  What is coming up for a car, in one list: the end of each current policy and
//  every open reminder. Dated ones nearest first, then those due only by a
//  reading, the nearest reading first.
//

import Foundation

nonisolated enum UpcomingItem: Identifiable, Hashable {
    case policy(Policy)
    case reminder(Reminder)

    var id: UUID {
        switch self {
        case let .policy(policy): policy.id
        case let .reminder(reminder): reminder.id
        }
    }

    var date: Date? {
        switch self {
        case let .policy(policy): policy.endDate
        case let .reminder(reminder): reminder.dueDate
        }
    }

    var dueOdometer: Int? {
        if case let .reminder(reminder) = self { return reminder.dueOdometer }
        return nil
    }
}

extension Vehicle {
    /// Its policies that no later one has taken over from, ending soonest first.
    var currentPolicies: [Policy] {
        (policies ?? []).filter { !$0.isRenewed }.sorted { $0.endDate < $1.endDate }
    }

    /// Its reminders not yet done.
    var openReminders: [Reminder] {
        (reminders ?? []).filter { $0.completedAt == nil }
    }

    var upcoming: [UpcomingItem] {
        let items = currentPolicies.map(UpcomingItem.policy) + openReminders.map(UpcomingItem.reminder)
        return items.sorted { lhs, rhs in
            switch (lhs.date, rhs.date) {
            case let (left?, right?): left < right
            case (.some, nil): true
            case (nil, .some): false
            case (nil, nil): (lhs.dueOdometer ?? .max) < (rhs.dueOdometer ?? .max)
            }
        }
    }
}
