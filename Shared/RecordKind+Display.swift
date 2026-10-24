//
//  RecordKind+Display.swift
//  motlo
//
//  What each kind of record is called and shown with. The names are
//  translated in the String Catalog: "Tax" → "Vergi".
//

import SwiftUI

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
