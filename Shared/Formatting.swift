//
//  Formatting.swift
//  motlo
//
//  How domain values read on screen.
//

import Foundation
import MotloDomain

extension DistanceUnit {
    var symbol: String { UnitLength.kilometers.symbol }

    func format(_ value: Int) -> String {
        Measurement(value: Double(value), unit: UnitLength.kilometers)
            .formatted(.measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number))
    }
}

enum Money {
    /// An amount stored in minor units (kuruş, cent), in the user's number format.
    static func format(minor: Int, currency: String, wholeUnits: Bool = false) -> String {
        let digits = wholeUnits ? 0 : fractionDigits(currency)
        return decimal(minor: minor, currency: currency).formatted(.currency(code: currency).precision(.fractionLength(0...digits)))
    }

    /// A stored amount back as the number the owner typed.
    static func decimal(minor: Int, currency: String) -> Decimal {
        Decimal(minor) / pow(10, fractionDigits(currency))
    }

    /// An entered amount in minor units.
    static func minor(from amount: Decimal, currency: String) -> Int {
        var scaled = amount * pow(10, fractionDigits(currency))
        var rounded = Decimal()
        NSDecimalRound(&rounded, &scaled, 0, .plain)
        return NSDecimalNumber(decimal: rounded).intValue
    }

    static func symbol(_ currency: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currency
        return formatter.currencySymbol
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
        case let .obligation(.insurance, coverage?): coverage.title
        case let .obligation(kind, _): kind.title
        }
    }
}

extension RecordKind {
    var title: LocalizedStringResource {
        switch self {
        case .inspection: "Inspection"
        case .insurance: "Insurance"
        case .tax: "Vehicle tax"
        case .maintenance: "Service"
        case .repair: "Repair"
        case .expense: "Expense"
        case .other: "Other"
        }
    }

    var systemImage: String {
        switch self {
        case .inspection: "checkmark.seal"
        case .insurance: "shield.lefthalf.filled"
        case .tax: "building.columns"
        case .maintenance: "wrench.and.screwdriver"
        case .repair: "hammer"
        case .expense: "creditcard"
        case .other: "doc"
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

extension DocumentKind {
    var title: LocalizedStringResource {
        switch self {
        case .registration: "Registration certificate"
        case .insurancePolicy: "Insurance policy"
        case .inspectionReport: "Inspection report"
        case .invoice: "Invoice"
        case .salesContract: "Sales contract"
        case .warranty: "Warranty"
        case .other: "Other"
        }
    }
}

extension ExpenseCategory {
    var title: LocalizedStringResource {
        switch self {
        case .fuel: "Fuel"
        case .charging: "Charging"
        case .parking: "Parking"
        case .tolls: "Tolls"
        case .fine: "Fine"
        case .wash: "Car wash"
        case .tyres: "Tires"
        case .accessories: "Accessories"
        case .other: "Other"
        }
    }
}

extension ExpenseCategory {
    var systemImage: String {
        switch self {
        case .fuel: "fuelpump"
        case .charging: "bolt"
        case .parking: "parkingsign"
        case .tolls: "road.lanes"
        case .fine: "exclamationmark.triangle"
        case .wash: "drop"
        case .tyres: "circle.circle"
        case .accessories: "bag"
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
}
