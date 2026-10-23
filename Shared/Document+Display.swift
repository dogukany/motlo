//
//  Document+Display.swift
//  motlo
//
//  What each kind of document is called and shown with, what its fields are
//  called, how far away an end date reads, and how a file looks in a list.
//  The kinds are generic and translated in the String Catalog; a country's own
//  names ("Comprehensive", "Road tax") are what the owner types as its name.
//

import SwiftUI
import UniformTypeIdentifiers

extension DocumentKind {
    var title: LocalizedStringResource {
        switch self {
        case .insurance: "Insurance"
        case .inspection: "Inspection"
        case .tax: "Tax"
        case .registration: "Registration"
        case .other: "Other"
        }
    }

    var systemImage: String {
        switch self {
        case .insurance: "shield.lefthalf.filled"
        case .inspection: "checkmark.seal"
        case .tax: "building.columns"
        case .registration: "doc.text"
        case .other: "folder"
        }
    }

    // What its fields are called. Side by side, they are the whole difference
    // between a policy, an inspection, a tax and a registration.

    var providerLabel: LocalizedStringResource {
        switch self {
        case .insurance: "Insurer"
        case .inspection: "Station"
        case .tax, .registration, .other: "Issued By"
        }
    }

    var referenceLabel: LocalizedStringResource {
        self == .insurance ? "Policy Number" : "Number"
    }

    var startLabel: LocalizedStringResource {
        switch self {
        case .insurance, .other: "Starts"
        case .inspection: "Inspected On"
        case .tax: "Paid On"
        case .registration: "Issued On"
        }
    }

    var endLabel: LocalizedStringResource {
        switch self {
        case .insurance, .other: "Ends"
        case .inspection, .registration: "Valid Until"
        case .tax: "Next Payment"
        }
    }
}

extension VehicleDocument {
    /// The owner's name for it, or its kind's in the owner's language.
    @MainActor var title: String {
        if let name = name?.nonEmpty { return name }
        return String(localized: kind.title)
    }

    /// Days to its end date; nil while it has none.
    var daysLeft: Int? { endDate.map { Due.daysLeft(until: $0, now: .now) } }
}

extension DocumentFile {
    var contentType: UTType { UTType(typeIdentifier) ?? .data }

    var systemImage: String {
        if contentType.conforms(to: .pdf) { return "doc.richtext" }
        if contentType.conforms(to: .image) { return "photo" }
        return "doc"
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
    /// Red once it has passed, orange when it is close; otherwise grey.
    var style: AnyShapeStyle {
        switch self {
        case .overdue: AnyShapeStyle(.red)
        case .soon: AnyShapeStyle(.orange)
        case .upcoming: AnyShapeStyle(.secondary)
        }
    }
}
