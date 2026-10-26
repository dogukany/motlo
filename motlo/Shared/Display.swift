import SwiftUI
import UniformTypeIdentifiers

extension RecordKind {
    var title: LocalizedStringResource {
        switch self {
        case .fuel: "Fuel"
        case .maintenance: "Maintenance"
        case .repair: "Repair"
        case .inspection: "Inspection"
        case .insurance: "Insurance"
        case .tax: "Tax"
        case .parking: "Parking"
        case .toll: "Toll"
        case .wash: "Car Wash"
        case .fine: "Fine"
        case .odometer: "Odometer"
        case .other: "Other"
        }
    }

    var systemImage: String {
        switch self {
        case .fuel: "fuelpump"
        case .maintenance: "wrench.and.screwdriver"
        case .repair: "hammer"
        case .inspection: "checkmark.seal"
        case .insurance: "shield"
        case .tax: "building.columns"
        case .parking: "parkingsign"
        case .toll: "road.lanes"
        case .wash: "bubbles.and.sparkles"
        case .fine: "exclamationmark.triangle"
        case .odometer: "gauge.with.dots.needle.33percent"
        case .other: "ellipsis"
        }
    }
}

extension DocumentKind {
    var title: LocalizedStringResource {
        switch self {
        case .registration: "Registration"
        case .insurance: "Policy"
        case .inspection: "Inspection"
        case .other: "Other Document"
        }
    }

    var systemImage: String {
        switch self {
        case .registration: "person.text.rectangle"
        case .insurance: "shield"
        case .inspection: "checkmark.seal"
        case .other: "doc"
        }
    }
}

extension Document {
    /// The owner's name for it, otherwise what it is in the owner's language.
    @MainActor var displayTitle: String {
        title?.nonEmpty ?? String(localized: kind.title)
    }
}

extension VehicleRecord {
    /// What deleting it takes with it, said before it goes: its receipts, and
    /// for a one-off reminder it did, the reminder is to do again.
    @MainActor var deletionNote: Text {
        if let reminder, !reminder.repeats {
            return Text("Its files go with it, and \(reminder.title) is to do again.")
        }
        return Text("Its files go with it.")
    }
}

extension ReminderKind {
    var title: LocalizedStringResource {
        switch self {
        case .maintenance: "Maintenance"
        case .tax: "Tax"
        case .other: "Other"
        }
    }

    var systemImage: String {
        switch self {
        case .maintenance: "wrench.and.screwdriver"
        case .tax: "building.columns"
        case .other: "bell"
        }
    }
}

extension Reminder {
    /// The owner's name for it, or its kind's in the owner's language.
    @MainActor var title: String {
        if let name = name?.nonEmpty { return name }
        return String(localized: kind.title)
    }
}

extension UpcomingItem {
    @MainActor var title: String {
        switch self {
        case let .document(document): document.displayTitle
        case let .reminder(reminder): reminder.title
        }
    }

    var systemImage: String {
        switch self {
        case let .document(document): document.kind.systemImage
        case let .reminder(reminder): reminder.kind.systemImage
        }
    }

    /// How close it is; a document with no end is not close.
    @MainActor var status: Due.Status { remaining?.status ?? .upcoming }

    /// How close it is, and how that reads; nil for a document with no end.
    @MainActor var remaining: (text: String, status: Due.Status)? {
        if case let .document(document) = self, document.validUntil == nil { return nil }
        let days = Due.daysLeft(until: date, now: .now)
        return (Due.remainingText(daysLeft: days, until: date), Due.status(daysLeft: days))
    }
}

extension Due {
    /// "18 days", "4 months", "Today", "Tomorrow", "3 days late".
    static func remainingText(daysLeft days: Int, until end: Date) -> String {
        switch days {
        case ..<0: String(localized: "\(-days) days late")
        case 0: String(localized: "Today")
        case 1: String(localized: "Tomorrow")
        case 2...soonWithin: String(localized: "\(days) days")
        default: String(localized: "\(monthsLeft(until: end, now: .now)) months")
        }
    }
}

extension Due.Status {
    /// Deep terracotta once it has passed, terracotta when it is close; otherwise muted ink.
    var style: AnyShapeStyle {
        switch self {
        case .overdue: AnyShapeStyle(Color.overdue)
        case .soon: AnyShapeStyle(Color.attention)
        case .upcoming: AnyShapeStyle(Color.inkMuted)
        }
    }
}

extension Attachment {
    var contentType: UTType { UTType(typeIdentifier) ?? .data }

    var systemImage: String { Self.systemImage(typeIdentifier: typeIdentifier) }

    static func systemImage(typeIdentifier: String) -> String {
        let type = UTType(typeIdentifier) ?? .data
        if type.conforms(to: .pdf) { return "doc.richtext" }
        if type.conforms(to: .image) { return "photo" }
        return "doc"
    }
}
