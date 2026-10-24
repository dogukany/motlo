//
//  Upcoming.swift
//  motlo
//
//  What is coming up for a car, in one list, nearest first: the end of each
//  document the owner asked to be reminded of (on by default for policies and
//  inspections), and every open reminder. A projection, nothing stored.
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

    /// The day it is due: a document's end, a reminder's due day.
    var date: Date {
        switch self {
        case let .document(document): document.validUntil ?? .distantFuture
        case let .reminder(reminder): reminder.dueDate
        }
    }

    var vehicle: Vehicle? {
        switch self {
        case let .document(document): document.vehicle
        case let .reminder(reminder): reminder.vehicle
        }
    }
}

extension Vehicle {
    /// Its reminders not yet done.
    var openReminders: [Reminder] {
        (reminders ?? []).filter(\.isOpen)
    }

    var upcoming: [UpcomingItem] {
        let documents = (documents ?? []).filter(\.comesUp).map(UpcomingItem.document)
        return (documents + openReminders.map(UpcomingItem.reminder)).sorted { $0.date < $1.date }
    }
}
