//
//  Obligation+Display.swift
//  motlo
//
//  What each kind of obligation is called and shown with, what its fields are
//  called, and how far away an end date reads. The names are translated in the
//  String Catalog: "Comprehensive Insurance" → "Kasko".
//

import SwiftUI

extension ObligationKind {
    var title: LocalizedStringResource {
        switch self {
        case .liabilityInsurance: "Liability Insurance"
        case .comprehensiveInsurance: "Comprehensive Insurance"
        case .inspection: "Inspection"
        case .vehicleTax: "Vehicle Tax"
        case .other: "Other"
        }
    }

    var systemImage: String {
        switch self {
        case .liabilityInsurance: "shield"
        case .comprehensiveInsurance: "shield.lefthalf.filled"
        case .inspection: "checkmark.seal"
        case .vehicleTax: "building.columns"
        case .other: "bell"
        }
    }

    // What its fields are called. Side by side, they are the whole difference
    // between a policy, an inspection and a tax.

    var providerLabel: LocalizedStringResource {
        switch self {
        case .liabilityInsurance, .comprehensiveInsurance: "Insurer"
        case .inspection: "Station"
        case .vehicleTax, .other: "Provider"
        }
    }

    var startLabel: LocalizedStringResource {
        switch self {
        case .liabilityInsurance, .comprehensiveInsurance, .other: "Starts"
        case .inspection: "Inspected On"
        case .vehicleTax: "Paid On"
        }
    }

    var endLabel: LocalizedStringResource {
        switch self {
        case .liabilityInsurance, .comprehensiveInsurance, .other: "Ends"
        case .inspection: "Valid Until"
        case .vehicleTax: "Next Payment"
        }
    }
}

extension Obligation {
    /// The owner's name for it, or its kind's in the owner's language.
    @MainActor var name: String {
        if let customName = customName?.nonEmpty { return customName }
        return String(localized: kind.title)
    }

    /// Days to its end date; nil while it has none.
    var daysLeft: Int? { endDate.map { Due.daysLeft(until: $0, now: .now) } }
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
