import SwiftUI
import UniformTypeIdentifiers

// What things are called and shown with. The concepts are generic and
// translated in the String Catalog: "Tax" → "Vergi", "Policy" → "Poliçe".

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
        // Also under a ring in the Garage header, where about ten characters fit.
        case .registration: LocalizedStringResource("Registration", comment: "Document kind; keep it short")
        case .insurance: LocalizedStringResource("Policy", comment: "Document kind; keep it short")
        case .inspection: LocalizedStringResource("Inspection", comment: "Document kind; keep it short")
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
    @MainActor var displayTitle: String {
        title?.nonEmpty ?? String(localized: kind.title)
    }
}

extension Trip {
    @MainActor var displayTitle: String {
        title?.nonEmpty ?? endPlace ?? String(localized: "Trip on \(startedAt.short)")
    }

    /// "12 Oct", or "12–15 Oct" over several days.
    @MainActor var dates: String {
        guard let endedAt, !Calendar.current.isDate(startedAt, inSameDayAs: endedAt) else { return startedAt.short }
        return (startedAt..<endedAt).formatted(.interval.day().month(.abbreviated))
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
    @MainActor var title: String {
        name?.nonEmpty ?? String(localized: kind.title)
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

    /// A document with no end is never close.
    @MainActor var status: Due.Status { remaining?.status ?? .upcoming }

    /// Nil for a document with no end.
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
    /// Only what is late has a colour, on white only, never on the blue.
    /// What is close is said by its place and its action, and in ink.
    /// (2026-10-30: an orange for it read muddy beside the brand blue, a
    /// third accent in a card that already had red and blue.)
    var tint: Color? { self == .overdue ? .overdue : nil }

    /// For text: red when late, ink when close, muted otherwise.
    var style: AnyShapeStyle {
        switch self {
        case .overdue: AnyShapeStyle(Color.overdue)
        case .soon: AnyShapeStyle(Color.ink)
        case .upcoming: AnyShapeStyle(Color.inkMuted)
        }
    }

    /// Late or close: set in a heavier weight, as it has no colour of its own.
    var isPressing: Bool { self <= .soon }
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
