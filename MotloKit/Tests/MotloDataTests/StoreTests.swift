import Foundation
import MotloData
import MotloDomain
import SwiftData
import Testing

/// Every test gets its own empty in-memory store.
@MainActor
struct Store {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }

    init() throws {
        container = try MotloStore.container(inMemory: true)
    }

    @discardableResult
    func vehicle(plate: String = "34 MTL 026", mileage: Int? = nil) -> Vehicle {
        let vehicle = Vehicle(plate: plate, make: "Fiat")
        vehicle.model = "Egea"
        context.insert(vehicle)
        if let mileage {
            let reading = OdometerReading(value: mileage, date: .now, vehicle: vehicle)
            context.insert(reading)
        }
        return vehicle
    }

    func record(_ kind: RecordKind, on date: Date = .now, mileage: Int? = nil, of vehicle: Vehicle) -> VehicleRecord {
        let record = VehicleRecord(kindRaw: kind.rawValue, date: date, vehicle: vehicle)
        context.insert(record)
        record.setMileage(mileage, in: context)
        return record
    }

    func count<T: PersistentModel>(_ type: T.Type) throws -> Int {
        try context.fetchCount(FetchDescriptor<T>())
    }
}

@MainActor
@Suite("Mileage is stored once")
struct MileageTests {
    let store: Store

    init() throws {
        store = try Store()
    }

    @Test func aRecordsMileageBecomesTheVehiclesLatest() throws {
        let vehicle = store.vehicle(mileage: 40_000)
        let service = store.record(.maintenance, mileage: 48_250, of: vehicle)
        #expect(service.mileage == 48_250)
        #expect(vehicle.latestMileage == 48_250)
        // One reading for the vehicle, one that came with the service - not three.
        #expect(try store.count(OdometerReading.self) == 2)
    }

    @Test func editingARecordMovesItsReadingInsteadOfAddingOne() throws {
        let vehicle = store.vehicle()
        let service = store.record(.maintenance, mileage: 48_000, of: vehicle)
        service.setMileage(48_500, in: store.context)
        #expect(try store.count(OdometerReading.self) == 1)
        #expect(vehicle.latestMileage == 48_500)
    }

    @Test func clearingAMileageRemovesItsReading() throws {
        let vehicle = store.vehicle()
        let service = store.record(.maintenance, mileage: 48_000, of: vehicle)
        service.setMileage(nil, in: store.context)
        #expect(service.mileage == nil)
        #expect(try store.count(OdometerReading.self) == 0)
        #expect(vehicle.latestMileage == nil)
    }

    @Test func deletingARecordTakesItsReadingWithIt() throws {
        let vehicle = store.vehicle(mileage: 40_000)
        let service = store.record(.maintenance, mileage: 48_000, of: vehicle)
        store.context.delete(service)
        try store.context.save()
        #expect(try store.count(OdometerReading.self) == 1)
        #expect(vehicle.latestMileage == 40_000)
    }

    @Test func theLatestReadingWinsRegardlessOfEntryOrder() {
        let vehicle = store.vehicle(mileage: 48_000)
        let older = Calendar.current.date(byAdding: .month, value: -2, to: .now)!
        store.record(.fuel, on: older, mileage: 44_000, of: vehicle)
        #expect(vehicle.latestMileage == 48_000)
    }
}

@MainActor
@Suite("Spending")
struct SpendingTests {
    let store: Store

    init() throws {
        store = try Store()
    }

    @Test func amountsAreCountedOnceEach() {
        let vehicle = store.vehicle()
        let fuel = store.record(.fuel, mileage: 48_000, of: vehicle)
        fuel.amountMinor = 150_000
        let service = store.record(.maintenance, mileage: 48_000, of: vehicle)
        service.amountMinor = 420_000
        let start = Calendar.current.date(byAdding: .day, value: -1, to: .now)!
        #expect(vehicle.spending(from: start) == 570_000)
    }

    @Test func recordsOutsideThePeriodAreLeftOut() {
        let vehicle = store.vehicle()
        let lastYear = Calendar.current.date(byAdding: .year, value: -1, to: .now)!
        let old = store.record(.expense, on: lastYear, of: vehicle)
        old.amountMinor = 100_000
        let recent = store.record(.expense, of: vehicle)
        recent.amountMinor = 25_000
        let start = Calendar.current.date(byAdding: .month, value: -1, to: .now)!
        #expect(vehicle.spending(from: start) == 25_000)
    }

    @Test func anotherCurrencyDoesNotJoinTheTotal() {
        let vehicle = store.vehicle()
        let record = store.record(.expense, of: vehicle)
        record.amountMinor = 5_000
        record.currencyCode = "EUR"
        #expect(vehicle.spending(from: .distantPast) == 0)
    }
}

@MainActor
@Suite("Reminder lifecycle")
struct ReminderLifecycleTests {
    let store: Store

    init() throws {
        store = try Store()
    }
    let calendar = Calendar.current

    func reminder(_ kind: ReminderKind, of vehicle: Vehicle) -> VehicleReminder {
        let reminder = VehicleReminder(kindRaw: kind.rawValue, vehicle: vehicle)
        store.context.insert(reminder)
        return reminder
    }

    @Test func aDatedReminderShowsUpAsDue() throws {
        let vehicle = store.vehicle()
        let insurance = reminder(.insurance, of: vehicle)
        insurance.coverage = .liability
        insurance.dueDate = calendar.date(byAdding: .day, value: 10, to: .now)
        let next = try #require(vehicle.upcoming().first)
        #expect(next.due.status == .soon)
        #expect(next.reminder.kind == .insurance)
        #expect(next.due.vehicleID == vehicle.id)
    }

    @Test func aMileageReminderComparesAgainstTheLatestReading() throws {
        let vehicle = store.vehicle(mileage: 59_600)
        let service = reminder(.maintenance, of: vehicle)
        service.targetMileage = 60_000
        let next = try #require(vehicle.upcoming().first)
        #expect(next.due.status == .soon)
        #expect(next.due.distanceLeft == 400)
    }

    @Test func completingAOneOffReminderPutsItAway() {
        let vehicle = store.vehicle()
        let once = reminder(.other, of: vehicle)
        once.customTitle = "Change the wipers"
        once.dueDate = .now
        once.complete()
        #expect(once.isDone)
        #expect(vehicle.openReminders.isEmpty)
        #expect(vehicle.upcoming().isEmpty)
    }

    @Test func aRepeatingReminderRollsForwardInsteadOfClosing() throws {
        let vehicle = store.vehicle()
        let tax = reminder(.tax, of: vehicle)
        tax.dueDate = Fixture.date("2026-01-31")
        tax.repeatMonths = 6
        tax.complete(on: Fixture.date("2026-01-20"), calendar: Fixture.calendar)
        #expect(!tax.isDone)
        #expect(Fixture.day(tax.dueDate) == "2026-07-20")
        #expect(vehicle.openReminders.count == 1)
    }

    @Test func aRepeatingMileageReminderMovesItsTarget() {
        let vehicle = store.vehicle(mileage: 60_200)
        let service = reminder(.maintenance, of: vehicle)
        service.targetMileage = 60_000
        service.repeatDistance = 15_000
        service.complete(mileage: 60_200)
        #expect(!service.isDone)
        #expect(service.targetMileage == 75_200)
    }

    @Test func renewingMovesTheSameReminderForward() {
        let vehicle = store.vehicle()
        let insurance = reminder(.insurance, of: vehicle)
        insurance.coverage = .liability
        insurance.dueDate = Fixture.date("2026-10-01")
        insurance.renew(until: Fixture.date("2027-10-01"))
        #expect(Fixture.day(insurance.dueDate) == "2027-10-01")
        #expect(vehicle.openReminders.count == 1)
    }

    @Test func anOlderPolicyEnteredLaterDoesNotDragTheDateBack() {
        let vehicle = store.vehicle()
        let insurance = reminder(.insurance, of: vehicle)
        insurance.dueDate = Fixture.date("2027-10-01")
        insurance.renew(until: Fixture.date("2026-10-01"))
        #expect(Fixture.day(insurance.dueDate) == "2027-10-01")
    }

    @Test func renewingReopensAReminderThatWasDone() {
        let vehicle = store.vehicle()
        let inspection = reminder(.inspection, of: vehicle)
        inspection.dueDate = Fixture.date("2026-01-01")
        inspection.complete()
        inspection.renew(until: Fixture.date("2028-01-01"))
        #expect(!inspection.isDone)
        #expect(Fixture.day(inspection.dueDate) == "2028-01-01")
    }

    @Test func remindersMatchTheRecordThatRenewsThem() {
        let vehicle = store.vehicle()
        let liability = reminder(.insurance, of: vehicle)
        liability.coverage = .liability
        #expect(liability.matches(kind: .insurance, coverage: .liability))
        #expect(!liability.matches(kind: .insurance, coverage: .comprehensive))
        #expect(!liability.matches(kind: .tax, coverage: nil))
    }
}

@MainActor
@Suite("Deletion")
struct DeletionTests {
    let store: Store

    init() throws {
        store = try Store()
    }

    @Test func deletingAVehicleTakesEverythingItOwns() throws {
        let vehicle = store.vehicle(mileage: 40_000)
        let service = store.record(.maintenance, mileage: 48_000, of: vehicle)
        let reminder = VehicleReminder(kindRaw: ReminderKind.inspection.rawValue, vehicle: vehicle)
        store.context.insert(reminder)
        let document = VehicleDocument(kindRaw: DocumentKind.invoice.rawValue, data: Data("pdf".utf8),
                                       vehicle: vehicle, record: service)
        store.context.insert(document)
        try store.context.save()

        store.context.delete(vehicle)
        try store.context.save()

        #expect(try store.count(Vehicle.self) == 0)
        #expect(try store.count(VehicleRecord.self) == 0)
        #expect(try store.count(VehicleReminder.self) == 0)
        #expect(try store.count(OdometerReading.self) == 0)
        #expect(try store.count(VehicleDocument.self) == 0)
    }

    @Test func deletingARecordKeepsItsDocumentInTheLibrary() throws {
        let vehicle = store.vehicle()
        let service = store.record(.maintenance, of: vehicle)
        let document = VehicleDocument(kindRaw: DocumentKind.invoice.rawValue, data: Data("pdf".utf8),
                                       vehicle: vehicle, record: service)
        store.context.insert(document)
        try store.context.save()

        store.context.delete(service)
        try store.context.save()

        #expect(try store.count(VehicleRecord.self) == 0)
        #expect(try store.count(VehicleDocument.self) == 1)
        #expect(document.record == nil)
        #expect(document.vehicle?.id == vehicle.id)
    }
}

@MainActor
@Suite("Stored values")
struct StoredValueTests {
    let store: Store

    init() throws {
        store = try Store()
    }

    @Test func rawStringsSurviveAReload() throws {
        let vehicle = store.vehicle()
        vehicle.fuel = .diesel
        let record = store.record(.insurance, of: vehicle)
        record.coverage = .comprehensive
        record.quantity = 43.62
        try store.context.save()

        let reloaded = try #require(try store.context.fetch(FetchDescriptor<VehicleRecord>()).first)
        #expect(reloaded.kind == .insurance)
        #expect(reloaded.coverage == .comprehensive)
        #expect(reloaded.quantityMilli == 43_620)
        #expect(reloaded.quantity == 43.62)
        #expect(reloaded.vehicle?.fuel == .diesel)
    }

    @Test func aNewRecordInheritsTheVehiclesCurrency() {
        let vehicle = store.vehicle()
        #expect(vehicle.currencyCode == "TRY")
        #expect(store.record(.expense, of: vehicle).currencyCode == "TRY")
    }

    @Test func theDefaultsMatchTheDomainEnums() {
        // The models spell their defaults as literals; these are the strings they mean.
        #expect(RecordKind.other.rawValue == "other")
        #expect(ReminderKind.other.rawValue == "other")
        #expect(DocumentKind.other.rawValue == "other")
        #expect(VehicleRecord(kindRaw: "nonsense").kind == .other)
    }

    @Test func aVehicleReadsAsItsNickname() {
        let vehicle = store.vehicle()
        #expect(vehicle.displayName == "Fiat Egea")
        vehicle.nickname = "Beyaz Egea"
        #expect(vehicle.displayName == "Beyaz Egea")
        #expect(vehicle.subtitle == "Fiat Egea")
    }
}

/// Shared with the domain tests' fixture dates.
enum Fixture {
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return calendar
    }()

    static func date(_ string: String) -> Date {
        let parts = string.split(separator: "-").compactMap { Int($0) }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))!
    }

    static func day(_ date: Date?) -> String? {
        date.map { calendar.dateComponents([.year, .month, .day], from: $0) }
            .map { String(format: "%04d-%02d-%02d", $0.year!, $0.month!, $0.day!) }
    }
}

@MainActor
@Suite("Validity period")
struct ValidityPeriodTests {
    let store: Store

    init() throws {
        store = try Store()
    }

    private func day(_ offset: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: offset, to: .now) ?? .now
    }

    @Test func noPreviousRecordMeansNoPeriod() throws {
        let vehicle = store.vehicle()
        #expect(vehicle.lastValidityPeriod(for: .inspection) == nil)
    }

    @Test func aRecordWithoutAnEndDateIsIgnored() throws {
        let vehicle = store.vehicle()
        store.record(.inspection, on: day(-400), of: vehicle)
        #expect(vehicle.lastValidityPeriod(for: .inspection) == nil)
    }

    @Test func thePeriodIsTheLastRecordsOwnLength() throws {
        let vehicle = store.vehicle()
        let record = store.record(.inspection, on: day(-400), of: vehicle)
        record.validUntil = day(-400 + 730)
        #expect(vehicle.lastValidityPeriod(for: .inspection) == 730)
    }

    @Test func theMostRecentRecordWins() throws {
        let vehicle = store.vehicle()
        let old = store.record(.inspection, on: day(-800), of: vehicle)
        old.validUntil = day(-800 + 730)
        let recent = store.record(.inspection, on: day(-100), of: vehicle)
        recent.validUntil = day(-100 + 365)
        #expect(vehicle.lastValidityPeriod(for: .inspection) == 365)
    }

    @Test func eachKindKeepsItsOwnPeriod() throws {
        let vehicle = store.vehicle()
        let inspection = store.record(.inspection, on: day(-100), of: vehicle)
        inspection.validUntil = day(-100 + 730)
        let tax = store.record(.tax, on: day(-100), of: vehicle)
        tax.validUntil = day(-100 + 182)
        #expect(vehicle.lastValidityPeriod(for: .inspection) == 730)
        #expect(vehicle.lastValidityPeriod(for: .tax) == 182)
        #expect(vehicle.lastValidityPeriod(for: .insurance) == nil)
    }
}
