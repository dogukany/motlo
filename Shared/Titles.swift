//
//  Titles.swift
//  motlo
//
//  What the domain's concepts are called on screen, and the symbol that stands
//  for each. The names live in the String Catalog: "Vehicle tax" is "Vergi" in
//  Turkish and "Liability insurance" is "Trafik sigortası", and nothing in the
//  database knows that. This is the only place a country shows through.
//

import MotloData
import MotloDomain
import SwiftUI

extension RecordKind {
    var title: LocalizedStringResource {
        switch self {
        case .maintenance: "Service"
        case .repair: "Repair"
        case .expense: "Expense"
        case .renewal: "Renewal"
        }
    }

    var symbol: String {
        switch self {
        case .maintenance: "wrench.and.screwdriver"
        case .repair: "hammer"
        case .expense: "creditcard"
        case .renewal: "arrow.triangle.2.circlepath"
        }
    }

    /// What adding one is called.
    var addTitle: LocalizedStringResource {
        switch self {
        case .maintenance: "Log Service"
        case .repair: "Log Repair"
        case .expense: "Log Expense"
        case .renewal: "Renew"
        }
    }
}

extension ObligationCategory {
    var title: LocalizedStringResource {
        switch self {
        case .inspection: "Inspection"
        case .insurance: "Insurance"
        case .tax: "Tax"
        case .other: "Other"
        }
    }

    var symbol: String {
        switch self {
        case .inspection: "checkmark.seal"
        case .insurance: "shield.lefthalf.filled"
        case .tax: "building.columns"
        case .other: "ellipsis.circle"
        }
    }

    // What a renewal's fields are called. Kept side by side: together they are
    // the whole difference between a policy, an inspection and a tax payment.

    var amountLabel: LocalizedStringResource {
        switch self {
        case .inspection: "Fee"
        case .insurance: "Premium"
        case .tax, .other: "Amount"
        }
    }

    var startLabel: LocalizedStringResource {
        switch self {
        case .inspection: "Inspected on"
        case .insurance: "Starts"
        case .tax: "Paid on"
        case .other: "Date"
        }
    }

    var endLabel: LocalizedStringResource {
        switch self {
        case .inspection: "Valid until"
        case .insurance: "Policy ends"
        case .tax: "Next payment"
        case .other: "Ends"
        }
    }

    /// Who was paid, when there is someone worth naming.
    var providerLabel: LocalizedStringResource? {
        switch self {
        case .inspection: "Station"
        case .insurance: "Insurer"
        case .tax: nil
        case .other: "Place"
        }
    }

    /// An inspection is read off the car, so it asks for the mileage.
    var asksForMileage: Bool { self == .inspection }
}

extension ObligationTemplate {
    var title: LocalizedStringResource {
        switch self {
        case .inspection: "Inspection"
        case .liabilityInsurance: "Liability insurance"
        case .comprehensiveInsurance: "Comprehensive insurance"
        case .vehicleTax: "Vehicle tax"
        }
    }
}

extension ObligationName {
    var text: String {
        switch self {
        case let .custom(name): name
        case let .template(template): String(localized: template.title)
        case let .category(category): String(localized: category.title)
        }
    }
}

extension Obligation {
    /// The owner's name for it, or the template's in the owner's language.
    var name: String { nameSource.text }
}

extension ExpenseCategory {
    var title: LocalizedStringResource {
        switch self {
        case .parking: "Parking"
        case .tolls: "Tolls"
        case .fine: "Fine"
        case .wash: "Car wash"
        case .tyres: "Tires"
        case .accessories: "Accessories"
        case .cleaning: "Detailing"
        case .other: "Other"
        }
    }

    var symbol: String {
        switch self {
        case .parking: "parkingsign"
        case .tolls: "road.lanes"
        case .fine: "exclamationmark.triangle"
        case .wash: "bubbles.and.sparkles"
        case .tyres: "tire"
        case .accessories: "bag"
        case .cleaning: "sparkles"
        case .other: "ellipsis"
        }
    }
}

extension DueStatus {
    /// Red when it has passed, amber when it is close; otherwise the ink.
    var color: Color {
        switch self {
        case .overdue: .statusOverdue
        case .soon: .statusSoon
        case .upcoming: .primary
        }
    }
}
