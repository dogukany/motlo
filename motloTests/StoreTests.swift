//
//  StoreTests.swift
//  motloTests
//
//  The model on an in-memory store: one fact in one place, the changes that
//  touch more than one model, and the rules the forms ask before they write.
//

import Foundation
import SwiftData
import Testing
@testable import motlo

@MainActor
struct StoreTests {
    private let container: ModelContainer
    private let context: ModelContext
    private let car: Vehicle

    init() throws {
        let schema = Schema(versionedSchema: MotloSchemaV1.self)
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        container = try ModelContainer(for: schema, configurations: [configuration])
        context = ModelContext(container)
        car = Vehicle(make: "Alfa Romeo")
        context.insert(car)
        try context.saveOrRollback()
    }

    // MARK: - Reminders

    @Test func aOneOffReminderIsDoneWhileItsRecordSaysSo() throws {
        let tax = Reminder(kind: .tax, vehicle: car)
        context.insert(tax)
        let paid = record(.tax)
        tax.complete(by: paid, nextDue: .now)
        try context.saveOrRollback()
        #expect(!tax.isOpen)

        try context.deleteAndSave(paid)
        #expect(tax.isOpen)
    }

    @Test func notDoneYetKeepsTheRecordButLetsItGo() throws {
        let tax = Reminder(kind: .tax, vehicle: car)
        context.insert(tax)
        let paid = record(.tax)
        tax.complete(by: paid, nextDue: .now)
        try context.saveOrRollback()

        tax.reopen()
        try context.saveOrRollback()
        #expect(tax.isOpen)
        #expect(paid.reminder == nil)
        #expect(car.records?.contains(paid) == true)
    }

    @Test func aRepeatingReminderMovesToItsNextDay() throws {
        let service = Reminder(kind: .maintenance, vehicle: car)
        service.repeatMonths = 6
        context.insert(service)
        let next = try #require(Calendar.current.date(byAdding: .month, value: 6, to: .now))
        service.complete(by: record(.maintenance), nextDue: next)
        try context.saveOrRollback()
        #expect(service.isOpen)
        #expect(Calendar.current.isDate(service.dueDate, inSameDayAs: next))
    }

    // MARK: - Readings

    @Test func aReadingMustFitTheOnesBeforeAndAfterIt() throws {
        record(.odometer, reading: 40_000, daysAgo: 60)
        let today = record(.odometer, reading: 50_000)
        try context.saveOrRollback()
        let monthAgo = try #require(Calendar.current.date(byAdding: .day, value: -30, to: .now))
        #expect(car.readingFits(45_000, on: monthAgo))
        #expect(!car.readingFits(60_000, on: monthAgo))
        #expect(!car.readingFits(30_000, on: monthAgo))
        // A reading may be corrected on its own day.
        #expect(car.readingFits(49_000, on: .now, excluding: today))
        #expect(car.odometer == 50_000)
    }

    // MARK: - Free plan

    @Test func onlyTheOldestVehicleChangesWithoutPro() throws {
        #expect(!FreePlan.canAddVehicle(toExisting: 1, isPro: false))
        #expect(FreePlan.canAddVehicle(toExisting: 1, isPro: true))

        let second = Vehicle(make: "Fiat")
        second.createdAt = .now.addingTimeInterval(60)
        context.insert(second)
        try context.saveOrRollback()
        let vehicles = [car, second]
        #expect(!vehicles.isLocked(car, isPro: false))
        #expect(vehicles.isLocked(second, isPro: false))
        #expect(!vehicles.isLocked(second, isPro: true))

        // Deleting is always allowed.
        try context.deleteAndSave(second)
    }

    // MARK: - Documents

    @Test func everyPeriodLeavesARecordEvenWithoutACost() throws {
        let policy = Document(kind: .insurance, vehicle: car)
        policy.validFrom = .now
        policy.validUntil = Calendar.current.date(byAdding: .year, value: 1, to: .now)
        context.insert(policy)
        policy.recordPeriod(starting: .now, amount: nil, odometer: nil, in: context)
        try context.saveOrRollback()
        let period = try #require(policy.records?.first)
        #expect(period.kind == .insurance)
        #expect(period.amount == nil)

        // Deleted, the policy leaves its periods in the records.
        try context.deleteAndSave(policy)
        #expect(car.records?.contains(period) == true)
    }

    // MARK: - Report

    @Test func theReportCountsFuelInTheUnitOfItsOwnYear() throws {
        let lastYear = Calendar.current.component(.year, from: .now) - 1
        for month in 1...3 {
            fill(.liters, on: try day(lastYear, month))
        }
        fill(.kilowattHours, on: .now)
        let report = VehicleReport(vehicle: car, year: Calendar.current.component(.year, from: .now))
        #expect(report.fuel?.unit == .kilowattHours)
    }

    // MARK: - Helpers

    @discardableResult
    private func record(_ kind: RecordKind, reading: Int? = nil, daysAgo: Int = 0) -> VehicleRecord {
        let date = Calendar.current.date(byAdding: .day, value: -daysAgo, to: .now) ?? .now
        let record = VehicleRecord(vehicle: car, kind: kind, date: date)
        record.odometer = reading
        context.insert(record)
        return record
    }

    private func fill(_ unit: QuantityUnit, on date: Date) {
        let fill = VehicleRecord(vehicle: car, kind: .fuel, date: date)
        fill.quantity = 40 * Quantity.scale
        fill.quantityUnitRaw = unit.rawValue
        context.insert(fill)
    }

    private func day(_ year: Int, _ month: Int) throws -> Date {
        try #require(Calendar.current.date(from: DateComponents(year: year, month: month, day: 15, hour: 12)))
    }
}
