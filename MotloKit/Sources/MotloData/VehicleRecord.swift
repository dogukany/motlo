//
//  VehicleRecord.swift
//  MotloData
//
//  Something that happened and was paid for: a service, a repair, an expense,
//  or one period of an obligation. The kind decides which fields carry meaning.
//

import Foundation
import MotloDomain
import SwiftData

@Model
public final class VehicleRecord {
    public var id: UUID = UUID()
    public var kindRaw: String = "expense"
    /// Expenses only.
    public var expenseCategoryRaw: String?
    /// The day it happened: the service, the payment, the start of the policy.
    public var date: Date = Date.now
    /// Renewals only: how far this period reaches — the policy's end, the
    /// inspection's validity, the next tax payment.
    public var validUntil: Date?
    /// In the currency's minor unit (kuruş, cent).
    public var amountMinor: Int?
    public var currencyCode: String?
    /// The workshop, station, insurer or shop.
    public var providerName: String?
    public var notes: String?

    public var vehicle: Vehicle?
    /// Renewals only: the obligation this period belongs to.
    public var obligation: Obligation?
    /// The mileage at the time, if the owner gave one. Kept as a reading so a
    /// vehicle's mileage lives in exactly one place.
    @Relationship(deleteRule: .cascade, inverse: \OdometerReading.record)
    public var odometerReading: OdometerReading?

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
        get { RecordKind(rawValue: kindRaw) ?? .expense }
        set { kindRaw = newValue.rawValue }
    }

    public var expenseCategory: ExpenseCategory? {
        get { expenseCategoryRaw.flatMap(ExpenseCategory.init) }
        set { expenseCategoryRaw = newValue?.rawValue }
    }

    /// A renewal's period, as the days' noons so they read the same in any time
    /// zone. Reaching its obligation's setup date retires that date.
    public func setPeriod(from start: Date, until end: Date, calendar: Calendar = .current) {
        date = calendar.noon(of: start)
        validUntil = calendar.noon(of: end)
        if let validUntil { obligation?.retireSetupDate(reachedBy: validUntil) }
    }

    /// Clears what this kind does not carry: only a renewal belongs to an
    /// obligation and covers a period, and only an expense has a category.
    public func enforceKindRules() {
        if kind != .renewal {
            obligation = nil
            validUntil = nil
        }
        if kind != .expense { expenseCategory = nil }
    }

    /// The mileage the record was logged at, which is stored as a reading.
    public var mileage: Int? { odometerReading?.value }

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
