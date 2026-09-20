//
//  Titles.swift
//  motlo
//
//  What the domain's concepts are called on screen, and the symbol that stands
//  for each. The names live in the String Catalog: "Vehicle tax" is "Vergi" in
//  Turkish and "Liability insurance" is "Trafik sigortası", and nothing in the
//  database knows that. This is the only place a country shows through.
//

import MotloDomain
import SwiftUI

extension RecordKind {
    var title: LocalizedStringResource {
        switch self {
        case .maintenance: "Service"
        case .repair: "Repair"
        case .inspection: "Inspection"
        case .insurance: "Insurance"
        case .tax: "Vehicle tax"
        case .fuel: "Fuel"
        case .expense: "Expense"
        case .other: "Other"
        }
    }

    var symbol: String {
        switch self {
        case .maintenance: "wrench.and.screwdriver"
        case .repair: "hammer"
        case .inspection: "checkmark.seal"
        case .insurance: "shield.lefthalf.filled"
        case .tax: "building.columns"
        case .fuel: "fuelpump"
        case .expense: "creditcard"
        case .other: "ellipsis.circle"
        }
    }

    /// What adding one is called in a menu.
    var addTitle: LocalizedStringResource {
        switch self {
        case .maintenance: "Log Service"
        case .repair: "Log Repair"
        case .inspection: "Log Inspection"
        case .insurance: "Log Insurance"
        case .tax: "Log Vehicle Tax"
        case .fuel: "Log Fuel"
        case .expense: "Log Expense"
        case .other: "Log Other"
        }
    }
}

extension ReminderKind {
    /// A named reminder of its own gets the bell; the rest look like the record
    /// they will turn into.
    var symbol: String { self == .other ? "bell" : recordKind.symbol }

    var title: LocalizedStringResource {
        switch self {
        case .inspection: "Inspection"
        case .insurance: "Insurance"
        case .tax: "Vehicle tax"
        case .maintenance: "Service"
        case .other: "Other"
        }
    }
}

extension InsuranceCoverage {
    var title: LocalizedStringResource {
        switch self {
        case .liability: "Liability insurance"
        case .comprehensive: "Comprehensive insurance"
        case .other: "Other insurance"
        }
    }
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

extension FuelType {
    var title: LocalizedStringResource {
        switch self {
        case .petrol: "Gasoline"
        case .diesel: "Diesel"
        case .lpg: "LPG"
        case .hybrid: "Hybrid"
        case .electric: "Electric"
        case .other: "Other"
        }
    }

    /// What a fill-up is measured in: litres, or kilowatt-hours for an electric car.
    var quantityUnit: LocalizedStringResource { isElectric ? "kWh" : "L" }
}

extension DocumentKind {
    var title: LocalizedStringResource {
        switch self {
        case .registration: "Registration"
        case .insurancePolicy: "Insurance policy"
        case .inspectionReport: "Inspection report"
        case .invoice: "Invoice"
        case .salesContract: "Sales contract"
        case .warranty: "Warranty"
        case .other: "Other"
        }
    }

    var symbol: String {
        switch self {
        case .registration: "doc.text"
        case .insurancePolicy: "shield.lefthalf.filled"
        case .inspectionReport: "checkmark.seal"
        case .invoice: "receipt"
        case .salesContract: "signature"
        case .warranty: "checkmark.shield"
        case .other: "doc"
        }
    }
}

extension DueStatus {
    /// Red when it has passed, amber when it is close, otherwise the app's blue.
    var color: Color {
        switch self {
        case .overdue: .statusOverdue
        case .soon: .statusSoon
        case .upcoming: .accentColor
        }
    }
}
