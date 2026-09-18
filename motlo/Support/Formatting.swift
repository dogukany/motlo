//
//  Formatting.swift
//  motlo
//
//  How domain values read on screen.
//

import Foundation
import MotloDomain

extension DistanceUnit {
    var symbol: String { unitLength.symbol }

    func format(_ value: Int) -> String {
        Measurement(value: Double(value), unit: unitLength)
            .formatted(.measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number))
    }

    private var unitLength: UnitLength { self == .miles ? .miles : .kilometers }
}

enum Money {
    /// An amount stored in minor units (kuruş, cent), in the user's number format.
    static func format(minor: Int, currency: String, wholeUnits: Bool = false) -> String {
        let digits = fractionDigits(currency)
        let amount = Decimal(minor) / pow(10, digits)
        return amount.formatted(.currency(code: currency).precision(.fractionLength(wholeUnits ? 0 : digits)))
    }

    private static func fractionDigits(_ currency: String) -> Int {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currency
        return formatter.maximumFractionDigits
    }
}

extension DueSubject {
    var title: LocalizedStringResource {
        switch self {
        case .obligation(.inspection, _): "Inspection"
        case .obligation(.insurance, .liability?): "Liability insurance"
        case .obligation(.insurance, .comprehensive?): "Comprehensive insurance"
        case .obligation(.insurance, _): "Insurance"
        case .obligation(.tax, _): "Vehicle tax"
        case .obligation: "Other"
        case let .maintenance(item): item.title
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
}

extension MaintenanceItem {
    var title: LocalizedStringResource {
        switch self {
        case .engineOil: "Engine oil"
        case .oilFilter: "Oil filter"
        case .airFilter: "Air filter"
        case .cabinFilter: "Cabin filter"
        case .fuelFilter: "Fuel filter"
        case .sparkPlugs: "Spark plugs"
        case .timingBelt: "Timing belt"
        case .brakePads: "Brake pads"
        case .brakeFluid: "Brake fluid"
        case .coolant: "Coolant"
        case .transmissionFluid: "Transmission fluid"
        case .battery: "Battery"
        case .tyres: "Tires"
        case .tyreRotation: "Tire rotation"
        case .alignment: "Wheel alignment"
        case .airConditioning: "Air conditioning"
        }
    }

    func intervalDescription(in unit: DistanceUnit) -> String {
        let interval = defaultInterval(in: unit)
        return switch (interval.distance, interval.months) {
        case let (distance?, months?): String(localized: "Every \(unit.format(distance)) or \(months) months")
        case let (distance?, nil): String(localized: "Every \(unit.format(distance))")
        case let (nil, months?): String(localized: "Every \(months) months")
        case (nil, nil): ""
        }
    }
}
