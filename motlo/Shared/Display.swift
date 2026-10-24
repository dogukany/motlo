//
//  Display.swift
//  motlo
//
//  What records, documents, reminders and attachments are called and shown
//  with, and how far away a date or a reading reads. The concepts are generic
//  and translated in the String Catalog: "Tax" → "Vergi", "Liability
//  Insurance" → "Trafik sigortası".
//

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
        case .odometer: "gauge.with.dots.needle.33percent"
        case .other: "ellipsis"
        }
    }
}

extension InsuranceCoverage {
    var title: LocalizedStringResource {
        switch self {
        case .liability: "Liability Insurance"
        case .comprehensive: "Comprehensive Insurance"
        case .other: "Other Insurance"
        }
    }

    var systemImage: String {
        switch self {
        case .liability: "shield"
        case .comprehensive: "shield.lefthalf.filled"
        case .other: "shield.checkered"
        }
    }
}

extension DocumentKind {
    var title: LocalizedStringResource {
        switch self {
        case .registration: "Registration"
        case .insurance: "Insurance"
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
    /// The owner's name for it, otherwise its cover's or its kind's in the
    /// owner's language.
    @MainActor var displayTitle: String {
        if let title = title?.nonEmpty { return title }
        if let coverage { return String(localized: coverage.title) }
        return String(localized: kind.title)
    }

    /// What it is: its kind's, or for insurance its cover's.
    @MainActor var typeTitle: LocalizedStringResource { coverage?.title ?? kind.title }

    @MainActor var systemImage: String { coverage?.systemImage ?? kind.systemImage }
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
        case let .document(document): document.systemImage
        case let .reminder(reminder): reminder.kind.systemImage
        }
    }

    /// How close it is; one with nothing to count by is not close.
    @MainActor func status(odometer: Int?) -> Due.Status {
        remaining(odometer: odometer)?.status ?? .upcoming
    }

    /// How close it is, and how that reads: by date, by reading, or the closer of the two.
    @MainActor func remaining(odometer: Int?, now: Date = .now) -> (text: String, status: Due.Status)? {
        var byDate: (String, Due.Status)?
        if let date {
            let days = Due.daysLeft(until: date, now: now)
            byDate = (Due.remainingText(daysLeft: days, until: date), Due.status(daysLeft: days))
        }
        var byDistance: (String, Due.Status)?
        if let due = dueOdometer, let odometer, let unit = vehicle?.distanceUnit {
            let left = due - odometer
            byDistance = (Due.remainingText(distanceLeft: left, unit: unit), Due.status(distanceLeft: left))
        }
        switch (byDate, byDistance) {
        case let (date?, distance?): return distance.1 < date.1 ? distance : date
        case let (date?, nil): return date
        case let (nil, distance?): return distance
        default: return nil
        }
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

    /// "1.200 km", "300 km over".
    static func remainingText(distanceLeft left: Int, unit: DistanceUnit) -> String {
        left < 0 ? String(localized: "\(unit.format(-left)) over") : unit.format(left)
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

extension Trip {
    /// "Since 12 Oct" while under way; "12 Oct", or "12–14 Oct", once over.
    @MainActor var when: String {
        guard let end = endDate else { return String(localized: "Since \(startDate.short)") }
        let calendar = Calendar.current
        if calendar.isDate(startDate, inSameDayAs: end) { return startDate.short }
        let sameYear = calendar.isDate(startDate, equalTo: end, toGranularity: .year)
            && calendar.isDate(startDate, equalTo: .now, toGranularity: .year)
        let style: Date.IntervalFormatStyle = sameYear
            ? .interval.day().month(.abbreviated)
            : .interval.day().month(.abbreviated).year()
        return (startDate..<max(end, startDate)).formatted(style)
    }
}
