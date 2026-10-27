import Foundation
import SwiftData
import Testing
@testable import motlo

/// The model on an in-memory store, and the rules the forms ask before they write.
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

    @Test func completingAOneOffReminderClosesIt() throws {
        let tax = Reminder(kind: .tax, vehicle: car)
        context.insert(tax)
        tax.complete()
        try context.saveOrRollback()
        #expect(!tax.isOpen)
        #expect(car.openReminders.isEmpty)

        tax.reopen()
        try context.saveOrRollback()
        #expect(tax.isOpen)
    }

    @Test func completingARepeatingReminderMovesItOn() throws {
        let service = Reminder(kind: .maintenance, vehicle: car)
        service.repeatMonths = 6
        let due = try day(2026, 4, 30)
        service.dueDate = due
        context.insert(service)

        service.complete(now: due)
        try context.saveOrRollback()
        #expect(service.isOpen)
        #expect(service.completedAt == due)
        #expect(Calendar.current.isDate(service.dueDate, inSameDayAs: try day(2026, 10, 31)))
    }

    @Test func aLateRepeatingReminderMovesPastToday() throws {
        let service = Reminder(kind: .maintenance, vehicle: car)
        service.repeatMonths = 1
        service.dueDate = try day(2026, 1, 15)
        context.insert(service)

        service.complete(now: try day(2026, 3, 20))
        #expect(Calendar.current.isDate(service.dueDate, inSameDayAs: try day(2026, 4, 15)))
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

    @Test func readingBoundsSayWhichWayItIsOff() throws {
        record(.odometer, reading: 40_000, daysAgo: 60)
        record(.odometer, reading: 50_000)
        try context.saveOrRollback()
        let monthAgo = try #require(Calendar.current.date(byAdding: .day, value: -30, to: .now))
        let bounds = car.readingBounds(on: monthAgo)
        #expect(bounds.floor == 40_000)
        #expect(bounds.ceiling == 50_000)
        let today = car.readingBounds(on: .now)
        #expect(today.floor == 40_000)
        #expect(today.ceiling == nil)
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

    @Test func threeOpenRemindersWithoutPro() throws {
        let reminders = (0..<FreePlan.reminderLimit).map { _ in Reminder(kind: .other, vehicle: car) }
        reminders.forEach(context.insert)
        try context.saveOrRollback()
        #expect(!FreePlan.canAddReminder(toOpen: [car].openReminderCount, isPro: false))
        #expect(FreePlan.canAddReminder(toOpen: [car].openReminderCount, isPro: true))

        // One done makes room for the next.
        reminders[0].complete()
        try context.saveOrRollback()
        #expect(FreePlan.canAddReminder(toOpen: [car].openReminderCount, isPro: false))
    }

    // MARK: - Documents

    /// The Garage's rings and the documents list's bars read the same number.
    @Test func whatIsLeftOfAPeriod() {
        let policy = Document(kind: .insurance, vehicle: car)
        let start = Date(timeIntervalSinceReferenceDate: 0)
        policy.validFrom = start
        policy.validUntil = start.addingTimeInterval(100 * 86_400)
        #expect(policy.leftOfPeriod(now: start.addingTimeInterval(25 * 86_400)).map { ($0 * 100).rounded() } == 75)
        // Passed: nothing left, never below.
        #expect(policy.leftOfPeriod(now: start.addingTimeInterval(200 * 86_400)) == 0)
        // No start: taken as a year, so it isn't empty or full by default.
        policy.validFrom = nil
        #expect((policy.leftOfPeriod(now: start) ?? 0) > 0)
        // No end: no period at all.
        policy.validUntil = nil
        #expect(policy.leftOfPeriod() == nil)
    }

    // MARK: - Sync

    /// On until it is turned off, and read from the switch, so the store opens the way Settings shows.
    @Test func syncIsOnUntilTurnedOff() {
        let defaults = UserDefaults.standard
        let saved = defaults.object(forKey: PreferenceKey.iCloudSync)
        defer { defaults.set(saved, forKey: PreferenceKey.iCloudSync) }

        defaults.removeObject(forKey: PreferenceKey.iCloudSync)
        #expect(MotloStore.syncIsOn)
        defaults.set(false, forKey: PreferenceKey.iCloudSync)
        #expect(!MotloStore.syncIsOn)
    }

    // MARK: - Deleting

    @Test func aVehicleTakesEverythingWithIt() throws {
        let policy = Document(kind: .insurance, vehicle: car)
        context.insert(policy)
        context.insert(Reminder(kind: .tax, vehicle: car))
        let paid = record(.insurance)
        context.insert(motlo.Attachment(name: "Receipt", typeIdentifier: "com.adobe.pdf", data: Data([1]), owner: .record(paid)))
        try context.saveOrRollback()

        try context.deleteAndSave(car)
        #expect(try context.fetchCount(FetchDescriptor<VehicleRecord>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Document>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Reminder>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<motlo.Attachment>()) == 0)
    }

    // MARK: - Report

    @Test func theReportCountsOnlyWhatHasACost() throws {
        let year = Calendar.current.component(.year, from: .now)
        record(.fuel, amount: 1_000 * Amount.scale)
        record(.maintenance, amount: 3_000 * Amount.scale)
        record(.odometer, reading: 10_000)
        let report = VehicleReport(vehicle: car, year: year)
        #expect(report.total == 4_000 * Amount.scale)
        #expect(report.byKind.map(\.kind) == [.maintenance, .fuel])
    }

    // MARK: - Helpers

    @discardableResult
    private func record(_ kind: RecordKind, reading: Int? = nil, amount: Int? = nil, daysAgo: Int = 0) -> VehicleRecord {
        let date = Calendar.current.date(byAdding: .day, value: -daysAgo, to: .now) ?? .now
        let record = VehicleRecord(vehicle: car, kind: kind, date: date)
        record.odometer = reading
        record.amount = amount
        context.insert(record)
        return record
    }

    private func day(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try #require(Calendar.current.date(from: DateComponents(year: year, month: month, day: day, hour: 12)))
    }
}
