//
//  Models.swift
//  MotloData
//
//  motlo's data, in five models:
//
//    Vehicle           the car, its currency and its distance unit
//    VehicleRecord     something that happened and is paid for: a service, a
//                      repair, a policy, a tax payment, a fill-up, an expense
//    VehicleReminder   something still to come, by date, by mileage or both
//    OdometerReading   one mileage entry - the only place a mileage is stored
//    VehicleDocument   a PDF or photo, kept with the vehicle and, optionally,
//                      with the record it belongs to
//
//  The schema is not versioned: motlo has never shipped, so the models change
//  freely and a store from an older build is set aside rather than migrated.
//  From the first App Store release on, this becomes a `VersionedSchema` and
//  further changes come with a `SchemaMigrationPlan`.
//
//  Written to CloudKit's rules so sync can be turned on later without a
//  migration: every attribute has a default or is optional, every relationship
//  is optional and has an inverse, and there are no unique constraints. Enums
//  are stored as raw strings with typed accessors in Models+Access.swift.
//

import Foundation
import SwiftData

@Model
public final class Vehicle {
    /// Stable across devices; notifications and the selected-vehicle setting refer to it.
    public var id: UUID = UUID()
    public var plate: String = ""
    public var nickname: String?
    public var make: String = ""
    public var model: String?
    public var modelYear: Int?
    public var fuelRaw: String?
    /// Every amount on this vehicle's records is in this currency.
    public var currencyCode: String = "TRY"
    /// What the owner painted it: the colour the Garage wears for this vehicle.
    public var colorRaw: String = "blue"
    public var distanceUnitRaw: String = "kilometers"
    public var createdAt: Date = Date.now

    @Relationship(deleteRule: .cascade, inverse: \VehicleRecord.vehicle)
    public var records: [VehicleRecord]? = []
    @Relationship(deleteRule: .cascade, inverse: \VehicleReminder.vehicle)
    public var reminders: [VehicleReminder]? = []
    @Relationship(deleteRule: .cascade, inverse: \OdometerReading.vehicle)
    public var odometerReadings: [OdometerReading]? = []
    @Relationship(deleteRule: .cascade, inverse: \VehicleDocument.vehicle)
    public var documents: [VehicleDocument]? = []

    public init(plate: String = "", make: String = "", currencyCode: String = "TRY") {
        self.id = UUID()
        self.plate = plate
        self.make = make
        self.currencyCode = currencyCode
        self.createdAt = .now
    }
}

@Model
public final class VehicleRecord {
    public var id: UUID = UUID()
    public var kindRaw: String = "other"
    /// Insurance only.
    public var coverageRaw: String?
    /// Expenses only.
    public var expenseCategoryRaw: String?
    /// The day it happened: the service, the payment, the start of the policy.
    public var date: Date = Date.now
    /// Obligations only: how long this record covers — the policy's end, the
    /// inspection's validity, the period the tax was paid for.
    public var validUntil: Date?
    /// In the currency's minor unit (kuruş, cent).
    public var amountMinor: Int?
    public var currencyCode: String?
    /// The workshop, station, insurer or shop.
    public var providerName: String?
    public var notes: String?
    /// Fuel only: litres or kWh in thousandths, so 43.62 L is 43_620.
    public var quantityMilli: Int?
    /// Fuel only: whether the tank was filled, which is what makes consumption comparable.
    public var isFullTank: Bool = false

    public var vehicle: Vehicle?
    /// The mileage at the time, if the owner gave one. Kept as a reading so a
    /// vehicle's mileage lives in exactly one place.
    @Relationship(deleteRule: .cascade, inverse: \OdometerReading.record)
    public var odometerReading: OdometerReading?
    /// Invoices and policies. They outlive the record: deleting a service keeps
    /// its invoice in the vehicle's document library.
    @Relationship(deleteRule: .nullify, inverse: \VehicleDocument.record)
    public var documents: [VehicleDocument]? = []

    public init(kindRaw: String, date: Date = .now, vehicle: Vehicle? = nil) {
        self.id = UUID()
        self.kindRaw = kindRaw
        self.date = date
        self.vehicle = vehicle
        self.currencyCode = vehicle?.currencyCode
    }
}

@Model
public final class VehicleReminder {
    public var id: UUID = UUID()
    public var kindRaw: String = "other"
    /// Insurance only.
    public var coverageRaw: String?
    /// Only `.other` reminders are named by the owner; the rest read as their kind.
    public var customTitle: String?
    /// At least one of `dueDate` and `targetMileage` is set.
    public var dueDate: Date?
    public var targetMileage: Int?
    /// How it comes back once met: months from the date it was met, or a distance
    /// added to the mileage it was met at.
    public var repeatMonths: Int?
    public var repeatDistance: Int?
    public var notes: String?
    public var createdAt: Date = Date.now
    /// Set once it is met and does not repeat; done reminders are out of the way
    /// and never notify.
    public var completedAt: Date?

    public var vehicle: Vehicle?

    public init(kindRaw: String, vehicle: Vehicle? = nil) {
        self.id = UUID()
        self.kindRaw = kindRaw
        self.vehicle = vehicle
        self.createdAt = .now
    }
}

@Model
public final class OdometerReading {
    public var id: UUID = UUID()
    public var date: Date = Date.now
    public var value: Int = 0

    public var vehicle: Vehicle?
    /// Set when the reading came in with a record rather than on its own.
    public var record: VehicleRecord?

    public init(value: Int, date: Date = .now, vehicle: Vehicle? = nil) {
        self.id = UUID()
        self.value = value
        self.date = date
        self.vehicle = vehicle
    }
}

@Model
public final class VehicleDocument {
    public var id: UUID = UUID()
    public var kindRaw: String = "other"
    /// What the owner called it; the kind's name is used when it is empty.
    public var title: String?
    /// "pdf" or "jpeg" — what `data` holds.
    public var contentTypeRaw: String = "pdf"
    public var createdAt: Date = Date.now
    @Attribute(.externalStorage) public var data: Data?

    public var vehicle: Vehicle?
    public var record: VehicleRecord?

    public init(kindRaw: String, data: Data?, vehicle: Vehicle?, record: VehicleRecord? = nil) {
        self.id = UUID()
        self.kindRaw = kindRaw
        self.data = data
        self.vehicle = vehicle
        self.record = record
    }
}
