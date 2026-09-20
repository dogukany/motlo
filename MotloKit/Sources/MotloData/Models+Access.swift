//
//  Models+Access.swift
//  MotloData
//
//  Typed access to what the models store as strings, and the few rules that
//  keep them consistent: a mileage lives in one place, a reminder either rolls
//  forward or is done.
//

import Foundation
import MotloDomain
import SwiftData

// MARK: - Vehicle

extension Vehicle {
    public var fuel: FuelType? {
        get { fuelRaw.flatMap(FuelType.init) }
        set { fuelRaw = newValue?.rawValue }
    }

    public var distanceUnit: DistanceUnit {
        get { DistanceUnit(rawValue: distanceUnitRaw) ?? .kilometers }
        set { distanceUnitRaw = newValue.rawValue }
    }

    /// The nickname if there is one, otherwise the make and model.
    public var displayName: String {
        if let nickname, !nickname.isEmpty { return nickname }
        let name = [make, model].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
        return name.isEmpty ? plate : name
    }

    /// Make, model and year, without repeating whatever the name already says.
    public var subtitle: String {
        let makeAndModel = [make, model].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
        let parts = [
            (nickname?.isEmpty == false) ? makeAndModel : nil,
            modelYear.map(String.init),
        ]
        return parts.compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// Newest first.
    public var sortedRecords: [VehicleRecord] {
        (records ?? []).sorted { ($0.date, $0.id.uuidString) > ($1.date, $1.id.uuidString) }
    }

    public var openReminders: [VehicleReminder] {
        (reminders ?? []).filter { $0.completedAt == nil }
    }

    public var odometerHistory: OdometerHistory {
        OdometerHistory((odometerReadings ?? []).map { OdometerSnapshot(date: $0.date, value: $0.value) })
    }

    /// The most recent mileage the owner entered. Reminders are measured against
    /// this, never against an estimate.
    public var latestMileage: Int? { odometerHistory.latest?.value }

    /// Open reminders with how due each one is, most urgent first.
    public func upcoming(now: Date = .now, calculator: DueCalculator = DueCalculator()) -> [Upcoming] {
        let open = openReminders
        let evaluations = calculator.evaluate(open.map(\.snapshot), mileage: latestMileage, now: now)
        var upcoming: [Upcoming] = []
        for evaluation in evaluations {
            guard let reminder = open.first(where: { $0.id == evaluation.id }) else { continue }
            upcoming.append(Upcoming(reminder: reminder, due: evaluation))
        }
        return upcoming
    }

    /// Total spent in the vehicle's currency between two dates, in minor units.
    public func spending(from start: Date, to end: Date = .distantFuture) -> Int {
        (records ?? []).reduce(0) { total, record in
            guard record.date >= start, record.date < end,
                  record.currencyCode == currencyCode, let amount = record.amountMinor
            else { return total }
            return total + amount
        }
    }
}

/// A reminder and how close it is, which is how every screen shows one.
nonisolated public struct Upcoming: Identifiable {
    public let reminder: VehicleReminder
    public let due: DueEvaluation

    public init(reminder: VehicleReminder, due: DueEvaluation) {
        self.reminder = reminder
        self.due = due
    }

    public var id: UUID { due.id }
}

// MARK: - Record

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

// MARK: - Reminder

extension VehicleReminder {
    public var kind: ReminderKind {
        get { ReminderKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }

    public var coverage: InsuranceCoverage? {
        get { coverageRaw.flatMap(InsuranceCoverage.init) }
        set { coverageRaw = newValue?.rawValue }
    }

    public var isDone: Bool { completedAt != nil }

    public var snapshot: ReminderSnapshot {
        ReminderSnapshot(id: id, vehicleID: vehicle?.id ?? id, kind: kind, coverage: coverage,
                         title: customTitle, dueDate: dueDate, targetMileage: targetMileage,
                         isDone: completedAt != nil)
    }

    /// Whether this reminder is the one an obligation record renews.
    public func matches(kind: RecordKind, coverage: InsuranceCoverage?) -> Bool {
        self.kind.recordKind == kind && (kind != .insurance || self.coverage == coverage)
    }

    /// Meeting a reminder: it moves to its next date or target when it repeats, and
    /// is marked done when it doesn't. `date` and `mileage` are what it was met at.
    public func complete(on date: Date = .now, mileage: Int? = nil, calendar: Calendar = .current) {
        var rolled = false
        if let months = repeatMonths, dueDate != nil {
            dueDate = calendar.date(byAdding: .month, value: months, to: date)
            rolled = dueDate != nil
        }
        if let distance = repeatDistance, targetMileage != nil, let mileage {
            targetMileage = mileage + distance
            rolled = true
        }
        completedAt = rolled ? nil : date
    }

    /// Moves a renewed obligation to the new end date, keeping the reminder that is
    /// already there instead of piling up a second one.
    public func renew(until newDueDate: Date) {
        if let current = dueDate, current >= newDueDate, completedAt == nil { return }
        dueDate = newDueDate
        completedAt = nil
    }
}

// MARK: - Document

extension VehicleDocument {
    public var kind: DocumentKind {
        get { DocumentKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }

    /// What `data` holds: a PDF, or a JPEG photo.
    public var isPDF: Bool { contentTypeRaw == "pdf" }

    public var fileExtension: String { isPDF ? "pdf" : "jpg" }
}
