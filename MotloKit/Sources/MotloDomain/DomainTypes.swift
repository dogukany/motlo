//
//  DomainTypes.swift
//  MotloDomain
//
//  Country-neutral concepts. Local names such as "MTV" or "Kasko" never reach
//  the database; the name shown to the user comes from CountryRules.
//

import Foundation

/// What a record is. Obligations, maintenance and expenses share one record type.
public enum RecordKind: String, Codable, CaseIterable, Sendable {
    case inspection      // periodic roadworthiness test: TÜVTÜRK, MOT, HU…
    case insurance       // see InsuranceCoverage
    case tax             // annual vehicle tax: MTV, VED, Kfz-Steuer…
    case maintenance     // catalogue items, see MaintenanceItem
    case repair
    case expense         // see ExpenseCategory
    case other
}

public enum InsuranceCoverage: String, Codable, CaseIterable, Sendable {
    case liability       // mandatory third party (TR: trafik sigortası)
    case comprehensive   // optional (TR: kasko)
    case other
}

public enum ExpenseCategory: String, Codable, CaseIterable, Sendable {
    case fuel, charging, parking, tolls, fine, wash, tyres, accessories, other
}

public enum FuelType: String, Codable, CaseIterable, Sendable {
    case petrol, diesel, lpg, hybrid, electric, other
}

public enum DistanceUnit: String, Codable, CaseIterable, Sendable {
    case kilometers, miles
}

public enum DocumentKind: String, Codable, CaseIterable, Sendable {
    case registration, insurancePolicy, inspectionReport, invoice, salesContract, warranty, other
}

/// Maintenance catalogue. Intervals are defaults; the owner's manual always wins.
public enum MaintenanceItem: String, Codable, CaseIterable, Sendable {
    case engineOil, oilFilter, airFilter, cabinFilter, fuelFilter, sparkPlugs, timingBelt
    case brakePads, brakeFluid, coolant, transmissionFluid, battery, tyres, tyreRotation, alignment, airConditioning
}

public struct MaintenanceInterval: Sendable, Equatable {
    /// In the vehicle's distance unit.
    public var distance: Int?
    public var months: Int?

    public init(distance: Int?, months: Int?) {
        self.distance = distance
        self.months = months
    }
}

extension MaintenanceItem {
    /// Common interval; rounded to 500 miles where miles are used.
    public func defaultInterval(in unit: DistanceUnit) -> MaintenanceInterval {
        let km = kilometreInterval
        guard unit == .miles else { return km }
        return MaintenanceInterval(distance: km.distance.map { Int((Double($0) / 1.609344 / 500).rounded()) * 500 },
                                   months: km.months)
    }

    private var kilometreInterval: MaintenanceInterval {
        switch self {
        case .engineOil, .oilFilter, .cabinFilter: MaintenanceInterval(distance: 15_000, months: 12)
        case .airFilter, .fuelFilter: MaintenanceInterval(distance: 30_000, months: 24)
        case .sparkPlugs: MaintenanceInterval(distance: 60_000, months: 48)
        case .timingBelt: MaintenanceInterval(distance: 90_000, months: 60)
        case .brakePads: MaintenanceInterval(distance: 40_000, months: nil)
        case .brakeFluid, .airConditioning: MaintenanceInterval(distance: nil, months: 24)
        case .coolant, .transmissionFluid: MaintenanceInterval(distance: 60_000, months: 48)
        case .battery: MaintenanceInterval(distance: nil, months: 48)
        case .tyres: MaintenanceInterval(distance: 40_000, months: 60)
        case .tyreRotation: MaintenanceInterval(distance: 10_000, months: 12)
        case .alignment: MaintenanceInterval(distance: 20_000, months: 12)
        }
    }
}

// MARK: - Calculation inputs, independent of persistence

public struct VehicleSnapshot: Sendable {
    public var id: UUID
    public var firstRegistration: Date?
    /// Obligation periods before this date count as settled.
    public var trackingStart: Date

    public init(id: UUID, firstRegistration: Date?, trackingStart: Date) {
        self.id = id
        self.firstRegistration = firstRegistration
        self.trackingStart = trackingStart
    }
}

public struct RecordSnapshot: Sendable {
    public var kind: RecordKind
    public var coverage: InsuranceCoverage?
    public var date: Date
    public var nextDueDate: Date?
    public var mileage: Int?
    public var nextDueMileage: Int?
    public var maintenanceItems: [MaintenanceItem]

    public init(kind: RecordKind, coverage: InsuranceCoverage? = nil, date: Date, nextDueDate: Date? = nil,
                mileage: Int? = nil, nextDueMileage: Int? = nil, maintenanceItems: [MaintenanceItem] = []) {
        self.kind = kind
        self.coverage = coverage
        self.date = date
        self.nextDueDate = nextDueDate
        self.mileage = mileage
        self.nextDueMileage = nextDueMileage
        self.maintenanceItems = maintenanceItems
    }
}

public struct OdometerSnapshot: Sendable {
    public var date: Date
    public var value: Int

    public init(date: Date, value: Int) {
        self.date = date
        self.value = value
    }
}
