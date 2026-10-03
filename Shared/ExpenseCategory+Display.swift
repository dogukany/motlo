//
//  ExpenseCategory+Display.swift
//  motlo
//
//  What each category is called and shown with. The names are translated in
//  the String Catalog: "Tax" → "Vergi".
//

import MotloDomain
import SwiftUI

extension ExpenseCategory {
    var title: LocalizedStringResource {
        switch self {
        case .fuel: "Fuel"
        case .maintenance: "Maintenance"
        case .repair: "Repair"
        case .insurance: "Insurance"
        case .tax: "Tax"
        case .parking: "Parking"
        case .other: "Other"
        }
    }

    var systemImage: String {
        switch self {
        case .fuel: "fuelpump"
        case .maintenance: "wrench.and.screwdriver"
        case .repair: "hammer"
        case .insurance: "shield"
        case .tax: "building.columns"
        case .parking: "parkingsign"
        case .other: "ellipsis"
        }
    }
}
