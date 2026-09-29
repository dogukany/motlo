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
        // The models read days through the current calendar; pin it to the fixtures'.
        NSTimeZone.default = Fixture.calendar.timeZone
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

    func renewal(of obligation: Obligation, from start: String, until end: String) -> VehicleRecord {
        obligation.renew(from: Fixture.date(start), until: Fixture.date(end), in: context)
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
        store.record(.maintenance, on: older, mileage: 44_000, of: vehicle)
        #expect(vehicle.latestMileage == 48_000)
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
        store.record(.maintenance, mileage: 48_000, of: vehicle)
        let policy = vehicle.track(.liabilityInsurance, until: Fixture.date("2027-01-01"), in: store.context)
        store.renewal(of: policy, from: "2026-01-01", until: "2027-01-01")
        try store.context.save()

        store.context.delete(vehicle)
        try store.context.save()

        #expect(try store.count(Vehicle.self) == 0)
        #expect(try store.count(VehicleRecord.self) == 0)
        #expect(try store.count(Obligation.self) == 0)
        #expect(try store.count(OdometerReading.self) == 0)
    }

    @Test func deletingARenewalKeepsItsObligation() throws {
        let vehicle = store.vehicle()
        let inspection = vehicle.track(.inspection, in: store.context)
        let renewal = store.renewal(of: inspection, from: "2026-01-01", until: "2028-01-01")
        renewal.setMileage(52_000, in: store.context)
        try store.context.save()

        store.context.delete(renewal)
        try store.context.save()

        #expect(try store.count(Obligation.self) == 1)
        #expect(try store.count(OdometerReading.self) == 0)
        #expect(inspection.renewals.isEmpty)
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
        let policy = vehicle.track(.comprehensiveInsurance, in: store.context)
        store.renewal(of: policy, from: "2026-01-01", until: "2027-01-01")
        try store.context.save()

        let reloaded = try #require(try store.context.fetch(FetchDescriptor<VehicleRecord>()).first)
        #expect(reloaded.kind == .renewal)
        #expect(reloaded.obligation?.template == .comprehensiveInsurance)
        #expect(reloaded.obligation?.category == .insurance)
    }

    @Test func aNewRecordInheritsTheVehiclesCurrency() {
        let vehicle = store.vehicle()
        #expect(vehicle.currencyCode == "TRY")
        #expect(store.record(.expense, of: vehicle).currencyCode == "TRY")
    }

    @Test func theDefaultsMatchTheDomainEnums() {
        // The models spell their defaults as literals; these are the strings they mean.
        #expect(RecordKind.expense.rawValue == "expense")
        #expect(ObligationCategory.other.rawValue == "other")
        #expect(VehicleRecord(kindRaw: "nonsense").kind == .expense)
        let unknown = Obligation(category: .tax)
        unknown.categoryRaw = "nonsense"
        unknown.templateRaw = "nonsense"
        #expect(unknown.category == .other)
        #expect(unknown.template == nil)
    }

    @Test func kindsThatNoLongerExistReadAsExpense() {
        // Records logged before obligations had names must still open.
        for raw in ["fuel", "inspection", "insurance", "tax", "other"] {
            #expect(VehicleRecord(kindRaw: raw).kind == .expense)
        }
    }

    @Test func onlyARenewalBelongsToAnObligation() {
        let vehicle = store.vehicle()
        let tax = vehicle.track(.vehicleTax, in: store.context)
        let expense = store.record(.expense, of: vehicle)
        expense.obligation = tax
        expense.validUntil = Fixture.date("2027-01-01")
        expense.expenseCategory = .parking
        expense.enforceKindRules()
        #expect(expense.obligation == nil)
        #expect(expense.validUntil == nil)
        #expect(expense.expenseCategory == .parking)

        let renewal = store.renewal(of: tax, from: "2026-01-01", until: "2027-01-01")
        renewal.enforceKindRules()
        #expect(renewal.obligation?.id == tax.id)
        #expect(renewal.validUntil != nil)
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

    static func day(_ date: Date?, in calendar: Calendar = Fixture.calendar) -> String? {
        date.map { calendar.dateComponents([.year, .month, .day], from: $0) }
            .map { String(format: "%04d-%02d-%02d", $0.year!, $0.month!, $0.day!) }
    }

    static let london: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/London")!
        return calendar
    }()
}

@MainActor
@Suite("Obligations")
struct ObligationTests {
    let store: Store

    init() throws {
        store = try Store()
    }

    @Test func trackingATemplateStartsFromItsSetupDate() throws {
        let vehicle = store.vehicle()
        let inspection = vehicle.track(.inspection, until: Fixture.date("2027-11-19"), in: store.context)
        #expect(vehicle.trackedObligations.map(\.id) == [inspection.id])
        #expect(inspection.category == .inspection)
        #expect(inspection.nameSource == .template(.inspection))
        #expect(Fixture.day(inspection.dueDate) == "2027-11-19")
    }

    @Test func aTemplateIsTrackedOnce() {
        let vehicle = store.vehicle()
        let first = vehicle.track(.vehicleTax, in: store.context)
        let second = vehicle.track(.vehicleTax, until: Fixture.date("2027-01-31"), in: store.context)
        #expect(first.id == second.id)
        #expect((vehicle.obligations ?? []).count == 1)
        #expect(Fixture.day(first.setupDueDate) == "2027-01-31")
    }

    @Test func lettingGoKeepsHistoryAndTakingUpBringsItBack() throws {
        let vehicle = store.vehicle()
        let policy = vehicle.track(.liabilityInsurance, in: store.context)
        store.renewal(of: policy, from: "2026-03-15", until: "2027-03-15")
        policy.isTracked = false

        #expect(vehicle.trackedObligations.isEmpty)
        #expect(vehicle.dueItems().isEmpty)
        #expect((vehicle.records ?? []).count == 1)

        let back = vehicle.track(.liabilityInsurance, until: Fixture.date("2030-01-01"), in: store.context)
        #expect(back.id == policy.id)
        #expect(back.isTracked)
        #expect(back.renewals.count == 1)
        // Its history decides the date, not the one offered when taking it up.
        #expect(Fixture.day(back.dueDate) == "2027-03-15")
    }

    @Test func renamingAndClearingTheName() {
        let vehicle = store.vehicle()
        let tax = vehicle.track(.vehicleTax, in: store.context)
        tax.rename("  MTV ")
        #expect(tax.nameSource == .custom("MTV"))
        tax.rename("   ")
        #expect(tax.nameSource == .template(.vehicleTax))
    }

    @Test func somethingTheOwnerNames() {
        let vehicle = store.vehicle()
        let vignette = vehicle.track(named: "Otoyol vinyeti", category: .other,
                                     until: Fixture.date("2027-01-31"), in: store.context)
        #expect(vignette.nameSource == .custom("Otoyol vinyeti"))
        #expect(vignette.template == nil)
        #expect(vehicle.obligation(for: .vehicleTax) == nil)
        let unnamed = Obligation(category: .insurance)
        #expect(unnamed.nameSource == .category(.insurance))
    }

    @Test func aRenewalIsAPeriodOfItsObligation() {
        let vehicle = store.vehicle()
        let inspection = vehicle.track(.inspection, until: Fixture.date("2026-10-01"), in: store.context)
        let renewal = store.renewal(of: inspection, from: "2026-09-20", until: "2028-09-20")
        #expect(renewal.kind == .renewal)
        #expect(renewal.vehicle?.id == vehicle.id)
        #expect(renewal.currencyCode == vehicle.currencyCode)
        #expect(Fixture.day(inspection.dueDate) == "2028-09-20")
        #expect(inspection.renewals.map(\.id) == [renewal.id])
    }

    @Test func dueItemsCoverOnlyTrackedAndDated() {
        let vehicle = store.vehicle()
        let dated = vehicle.track(.inspection, until: Fixture.date("2027-01-01"), in: store.context)
        vehicle.track(.vehicleTax, in: store.context)
        let dropped = vehicle.track(.liabilityInsurance, until: Fixture.date("2027-02-01"), in: store.context)
        dropped.isTracked = false
        #expect(vehicle.dueItems().map(\.obligationID) == [dated.id])
        #expect(vehicle.dueSnapshot().vehicleID == vehicle.id)
    }

    @Test func renewingPastTheSetupDateRetiresIt() {
        let vehicle = store.vehicle()
        let policy = vehicle.track(.liabilityInsurance, until: Fixture.date("2027-03-01"), in: store.context)
        store.renewal(of: policy, from: "2025-03-01", until: "2026-03-01")
        #expect(policy.setupDueDate != nil)
        #expect(Fixture.day(policy.dueDate) == "2027-03-01")

        store.renewal(of: policy, from: "2027-03-01", until: "2028-03-01")
        #expect(policy.setupDueDate == nil)
        #expect(Fixture.day(policy.dueDate) == "2028-03-01")
    }

    @Test func storedDaysSurviveATimeZoneChange() {
        let vehicle = store.vehicle()
        let inspection = vehicle.track(.inspection, until: Fixture.date("2027-10-10"), in: store.context)
        #expect(Fixture.day(inspection.setupDueDate, in: Fixture.london) == "2027-10-10")
        let renewal = store.renewal(of: inspection, from: "2026-10-10", until: "2028-10-10")
        #expect(Fixture.day(renewal.date, in: Fixture.london) == "2026-10-10")
        #expect(Fixture.day(renewal.validUntil, in: Fixture.london) == "2028-10-10")
        inspection.setDueDate(Fixture.date("2029-01-05"))
        #expect(Fixture.day(inspection.setupDueDate, in: Fixture.london) == "2029-01-05")
    }
}
