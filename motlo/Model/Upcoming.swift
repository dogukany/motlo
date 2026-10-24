//
//  Upcoming.swift
//  motlo
//
//  What is coming up for a car, in one list: the end of each current insurance
//  policy and inspection (and of any other document the owner asked to be
//  reminded of), and every open reminder. A projection, nothing stored. Dated ones nearest first, then those
//  due only by a reading, the nearest reading first.
//

import Foundation

nonisolated enum UpcomingItem: Identifiable, Hashable {
    case document(Document)
    case reminder(Reminder)

    var id: UUID {
        switch self {
        case let .document(document): document.id
        case let .reminder(reminder): reminder.id
        }
    }

    var date: Date? {
        switch self {
        case let .document(document): document.validUntil
        case let .reminder(reminder): reminder.dueDate
        }
    }

    var vehicle: Vehicle? {
        switch self {
        case let .document(document): document.vehicle
        case let .reminder(reminder): reminder.vehicle
        }
    }

    var dueOdometer: Int? {
        if case let .reminder(reminder) = self { return reminder.dueOdometer }
        return nil
    }
}

extension Vehicle {
    /// Its reminders not yet done.
    var openReminders: [Reminder] {
        (reminders ?? []).filter(\.isOpen)
    }

    var upcoming: [UpcomingItem] {
        let expiring = currentDocuments.filter(\.comesUp)
        let items = expiring.map(UpcomingItem.document) + openReminders.map(UpcomingItem.reminder)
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
