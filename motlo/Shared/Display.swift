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

extension RecordPeriod {
    var title: LocalizedStringResource {
        switch self {
        case .all: "All Time"
        case .thisMonth: "This Month"
        case .lastThreeMonths: "Last 3 Months"
        case .thisYear: "This Year"
        case .lastYear: "Last Year"
        }
    }
}

extension RecordFilter {
    /// "Fuel, Maintenance", in the kinds' own order.
    var kindsTitle: String {
        RecordKind.allCases.filter(kinds.contains).map { String(localized: $0.title) }.joined(separator: ", ")
    }
}

extension DocumentKind {
    var title: LocalizedStringResource {
        switch self {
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

    // Typed, so either way the words are looked up in the String Catalog.

    /// Only a policy's and an inspection's: a document with no period has no start.
    var startTitle: LocalizedStringKey { self == .inspection ? "Inspection Date" : "Starts" }

    var endTitle: LocalizedStringKey { self == .insurance ? "Ends" : "Valid Until" }

    var numberTitle: LocalizedStringKey { self == .insurance ? "Policy Number" : "Number" }
}

extension Document {
    @MainActor var displayTitle: String {
        title?.nonEmpty ?? String(localized: kind.title)
    }
}

extension VehicleRecord {
    /// The note says more than the kind the tile already shows.
    @MainActor var displayTitle: String {
        notes ?? String(localized: kind.title)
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

    /// Its kind, said apart only once the owner named it: until then it is the title.
    @MainActor var namedKind: LocalizedStringResource? {
        switch self {
        case let .document(document): document.title?.nonEmpty == nil ? nil : document.kind.title
        case let .reminder(reminder): reminder.name?.nonEmpty == nil ? nil : reminder.kind.title
        }
    }
}

extension Due {
    /// "18 days", "4 months", "Today", "Tomorrow", "3 days late".
    static func remainingText(until end: Date, now: Date = .now) -> String {
        let days = daysLeft(until: end, now: now)
        return switch days {
        case ..<0: String(localized: "\(-days) days late")
        case 0: String(localized: "Today")
        case 1: String(localized: "Tomorrow")
        case 2...soonWithin: String(localized: "\(days) days")
        default: String(localized: "\(monthsLeft(until: end, now: now)) months")
        }
    }
}

extension Due.Status {
    /// For text: red when late, ink when close, muted otherwise. Only what is
    /// late has a colour, on white only, never on the blue; what is close is
    /// said by its place and its action, and in ink. (2026-10-30: an orange for
    /// it read muddy beside the brand blue, a third accent in a card that
    /// already had red and blue.)
    var style: Color {
        switch self {
        case .overdue: .overdue
        case .soon: .ink
        case .upcoming: .inkMuted
        }
    }
}

// MARK: - Search

// The Search tab finds documents, reminders and records on every car;
// History, records of one car.

@MainActor extension Document {
    func matches(_ query: String) -> Bool {
        anyContains([displayTitle, String(localized: kind.title), issuer, number, notes], query)
    }
}

@MainActor extension Reminder {
    func matches(_ query: String) -> Bool {
        anyContains([title, notes], query)
    }
}

@MainActor extension VehicleRecord {
    /// Its kind and its note; across the cars, its car's name too.
    func matches(_ query: String, byVehicle: Bool = false) -> Bool {
        anyContains([String(localized: kind.title), notes, byVehicle ? vehicle?.displayName : nil], query)
    }
}

private func anyContains(_ fields: [String?], _ query: String) -> Bool {
    fields.contains { $0?.localizedCaseInsensitiveContains(query) == true }
}

extension Attachment {
    var systemImage: String { Self.systemImage(typeIdentifier: typeIdentifier) }

    static func systemImage(typeIdentifier: String) -> String {
        let type = UTType(typeIdentifier) ?? .data
        if type.conforms(to: .pdf) { return "doc.richtext" }
        if type.conforms(to: .image) { return "photo" }
        return "doc"
    }
}

extension URL {
    /// motlo.app: support, the privacy policy and the terms.
    static let website = URL(string: "https://motlo.app")!
}
