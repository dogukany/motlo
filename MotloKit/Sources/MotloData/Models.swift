//
//  Models.swift
//  MotloData
//
//  Schema V1. It may change freely until the first App Store release; after
//  that it is frozen and changes go into MotloSchemaV2 with a migration stage.
//
//  Written to CloudKit's rules so sync can be turned on later: every property
//  has a default or is optional, relationships are optional with inverses, no
//  unique constraints. Enums are stored as raw strings with typed accessors below.
//

import Foundation
import MotloDomain
import SwiftData

public typealias Vehicle = MotloSchemaV1.Vehicle
public typealias VehicleRecord = MotloSchemaV1.VehicleRecord
public typealias OdometerReading = MotloSchemaV1.OdometerReading
public typealias VehicleDocument = MotloSchemaV1.VehicleDocument

public enum MotloSchemaV1: VersionedSchema {
    public static let versionIdentifier = Schema.Version(1, 0, 0)
    public static var models: [any PersistentModel.Type] {
        [Vehicle.self, VehicleRecord.self, OdometerReading.self, VehicleDocument.self]
    }

    @Model
    public final class Vehicle {
        /// Stable across devices; notifications and widgets refer to vehicles by it.
        public var id: UUID = UUID()
        public var plate: String = ""
        public var nickname: String?
        public var make: String = ""
        public var model: String?
        public var modelYear: Int?
        public var fuelRaw: String?
        public var countryCode: String = "TR"
        /// Fixed when the vehicle is added so stored mileages keep their meaning.
        public var distanceUnitRaw: String = DistanceUnit.kilometers.rawValue
        public var createdAt: Date = Date.now

        @Relationship(deleteRule: .cascade, inverse: \VehicleRecord.vehicle)
        public var records: [VehicleRecord]? = []
        @Relationship(deleteRule: .cascade, inverse: \OdometerReading.vehicle)
        public var odometerReadings: [OdometerReading]? = []
        @Relationship(deleteRule: .cascade, inverse: \VehicleDocument.vehicle)
        public var documents: [VehicleDocument]? = []

        public init(plate: String, make: String, countryCode: String) {
            let country = Country(code: countryCode)
            self.plate = plate
            self.make = make
            self.countryCode = country.code
            self.distanceUnitRaw = country.distanceUnit.rawValue
        }
    }

    @Model
    public final class VehicleRecord {
        public var kindRaw: String = RecordKind.other.rawValue
        public var coverageRaw: String?
        public var expenseCategoryRaw: String?
        public var maintenanceItemsRaw: [String] = []
        /// The day of the service or payment, or the start of the policy.
        public var date: Date = Date.now
        /// Obligations only: policy expiry, inspection validity or the next tax installment.
        public var nextDueDate: Date?
        public var mileage: Int?
        /// In the currency's minor unit (kuruş, cent).
        public var amountMinor: Int?
        public var currencyCode: String?
        /// Garage, fuel station or insurer.
        public var providerName: String?
        public var notes: String?

        public var vehicle: Vehicle?
        @Relationship(deleteRule: .cascade, inverse: \VehicleDocument.record)
        public var documents: [VehicleDocument]? = []

        /// Records are created through the factories below, one per kind.
        init(kind: RecordKind, date: Date, vehicle: Vehicle) {
            self.kindRaw = kind.rawValue
            self.date = date
            self.currencyCode = vehicle.country.currencyCode
            self.vehicle = vehicle
        }
    }

    @Model
    public final class OdometerReading {
        public var date: Date = Date.now
        public var value: Int = 0
        public var vehicle: Vehicle?

        public init(value: Int, date: Date, vehicle: Vehicle) {
            self.value = value
            self.date = date
            self.vehicle = vehicle
        }
    }

    /// Always belongs to a vehicle; the initializers keep it that way.
    @Model
    public final class VehicleDocument {
        public var kindRaw: String = DocumentKind.other.rawValue
        public var createdAt: Date = Date.now
        /// A PDF.
        @Attribute(.externalStorage) public var data: Data?

        public var vehicle: Vehicle?
        public var record: VehicleRecord?

        /// A document of the vehicle itself, such as its registration certificate.
        public init(kind: DocumentKind, data: Data, vehicle: Vehicle) {
            self.kindRaw = kind.rawValue
            self.data = data
            self.vehicle = vehicle
        }

        /// A document added to a record, such as an invoice. It also belongs to the record's vehicle.
        public init(kind: DocumentKind, data: Data, record: VehicleRecord) {
            self.kindRaw = kind.rawValue
            self.data = data
            self.record = record
            self.vehicle = record.vehicle
        }
    }
}

// MARK: - Typed access

extension Vehicle {
    public var fuel: FuelType? {
        get { fuelRaw.flatMap(FuelType.init) }
        set { fuelRaw = newValue?.rawValue }
    }

    public var distanceUnit: DistanceUnit { DistanceUnit(rawValue: distanceUnitRaw) ?? .kilometers }
    public var country: Country { Country(code: countryCode) }

    public var displayName: String {
        nickname ?? [make, model].compactMap { $0 }.joined(separator: " ")
    }

    public func dueItems(now: Date = .now, calendar: Calendar = .current) -> [DueItem] {
        DueCalculator(distanceUnit: distanceUnit, calendar: calendar).dueItems(
            vehicleID: id,
            records: (records ?? []).map(\.snapshot),
            readings: odometerHistory,
            now: now)
    }

    /// Today's mileage, projected from the daily average; the last entry when there is none.
    public func estimatedOdometer(now: Date = .now) -> Int? {
        DueCalculator(distanceUnit: distanceUnit).currentDistance(odometerHistory, now: now)
    }

    /// Distance a day over the last year; nil until two entries are a week apart.
    public func dailyDistance(now: Date = .now) -> Double? {
        DueCalculator(distanceUnit: distanceUnit).dailyDistance(odometerHistory, now: now)
    }

    /// The most recent mileage the owner entered, from a reading or a record.
    public var lastOdometer: OdometerSnapshot? {
        odometerHistory.max { $0.date < $1.date }
    }

    /// Total spent since `start`, in minor units of the vehicle's currency.
    public func spending(since start: Date) -> Int {
        let currency = country.currencyCode
        return (records ?? [])
            .filter { $0.date >= start && $0.currencyCode == currency }
            .reduce(0) { $0 + ($1.amountMinor ?? 0) }
    }

    /// Odometer readings plus the mileage on records, so a service's mileage is never entered twice.
    var odometerHistory: [OdometerSnapshot] {
        (odometerReadings ?? []).map(\.snapshot)
            + (records ?? []).compactMap { record in record.mileage.map { OdometerSnapshot(date: record.date, value: $0) } }
    }
}

extension VehicleRecord {
    public var kind: RecordKind {
        get { RecordKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }

    public var coverage: InsuranceCoverage? {
        get { coverageRaw.flatMap(InsuranceCoverage.init) }
        set { coverageRaw = newValue?.rawValue }
    }

    public var expenseCategory: ExpenseCategory? {
        get { expenseCategoryRaw.flatMap(ExpenseCategory.init) }
        set { expenseCategoryRaw = newValue?.rawValue }
    }

    public var maintenanceItems: [MaintenanceItem] {
        get { maintenanceItemsRaw.compactMap(MaintenanceItem.init) }
        set { maintenanceItemsRaw = newValue.map(\.rawValue) }
    }

    var snapshot: RecordSnapshot {
        RecordSnapshot(kind: kind, coverage: coverage, date: date, nextDueDate: nextDueDate,
                       mileage: mileage, maintenanceItems: maintenanceItems)
    }
}

// MARK: - Creating records

/// Each kind asks for what it needs, so a record is never missing its vehicle, its
/// currency or its kind's essentials. Shared details (mileage, amount, provider,
/// notes) are set afterwards.
extension VehicleRecord {
    public static func inspection(on date: Date, validUntil: Date, vehicle: Vehicle) -> VehicleRecord {
        let record = VehicleRecord(kind: .inspection, date: date, vehicle: vehicle)
        record.nextDueDate = validUntil
        return record
    }

    public static func insurance(_ coverage: InsuranceCoverage, from start: Date, until end: Date, vehicle: Vehicle) -> VehicleRecord {
        let record = VehicleRecord(kind: .insurance, date: start, vehicle: vehicle)
        record.coverage = coverage
        record.nextDueDate = end
        return record
    }

    public static func tax(paidOn date: Date, nextDueDate: Date, vehicle: Vehicle) -> VehicleRecord {
        let record = VehicleRecord(kind: .tax, date: date, vehicle: vehicle)
        record.nextDueDate = nextDueDate
        return record
    }

    public static func maintenance(_ items: [MaintenanceItem], on date: Date, mileage: Int?, vehicle: Vehicle) -> VehicleRecord {
        let record = VehicleRecord(kind: .maintenance, date: date, vehicle: vehicle)
        record.maintenanceItems = items
        record.mileage = mileage
        return record
    }

    public static func repair(on date: Date, vehicle: Vehicle) -> VehicleRecord {
        VehicleRecord(kind: .repair, date: date, vehicle: vehicle)
    }

    public static func expense(_ category: ExpenseCategory, amountMinor: Int, on date: Date, vehicle: Vehicle) -> VehicleRecord {
        let record = VehicleRecord(kind: .expense, date: date, vehicle: vehicle)
        record.expenseCategory = category
        record.amountMinor = amountMinor
        return record
    }
}

extension OdometerReading {
    var snapshot: OdometerSnapshot { OdometerSnapshot(date: date, value: value) }
}

extension VehicleDocument {
    public var kind: DocumentKind {
        get { DocumentKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }
}
