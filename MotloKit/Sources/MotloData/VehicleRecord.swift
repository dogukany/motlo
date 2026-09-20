//
//  VehicleRecord.swift
//  MotloData
//
//  Something that happened and was paid for: a service, a repair, a policy, a
//  tax payment, a fill-up, an expense. The kind decides which of its fields
//  carry meaning.
//

import Foundation
import MotloDomain
import SwiftData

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

    /// The mileage the record was logged at, which is stored as a reading.
    public var mileage: Int? { odometerReading?.value }

    /// Litres or kWh, as the owner typed them.
    public var quantity: Decimal? {
        get { quantityMilli.map { Decimal($0) / 1_000 } }
        set { quantityMilli = newValue.map { NSDecimalNumber(decimal: $0 * 1_000).intValue } }
    }

    /// Adds, updates or removes this record's mileage entry, so the same mileage
    /// is never stored twice.
    public func setMileage(_ value: Int?, in context: ModelContext) {
        guard let value else {
            if let reading = odometerReading {
                // Detached from both sides first, so the vehicle stops counting it
                // before the context is next saved.
                odometerReading = nil
                reading.vehicle = nil
                context.delete(reading)
            }
            return
        }
        if let reading = odometerReading {
            reading.value = value
            reading.date = date
        } else {
            let reading = OdometerReading(value: value, date: date, vehicle: vehicle)
            context.insert(reading)
            reading.record = self
            odometerReading = reading
        }
    }
}
