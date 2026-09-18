import Foundation
import MotloData
import MotloDomain
import SwiftData
import Testing

// Each test keeps its container alive: SwiftData won't create a model before a
// container exists, and a context must not outlive its container.
@Suite("Store")
struct MotloStoreTests {
    let day: TimeInterval = 86_400

    @Test func vehicleTakesCountryDefaults() throws {
        let container = try MotloStore.container(inMemory: true)
        let vehicle = Vehicle(plate: "AB12 CDE", make: "Ford", countryCode: "gb")
        container.mainContext.insert(vehicle)
        #expect(vehicle.countryCode == "GB")
        #expect(vehicle.distanceUnit == .miles)
    }

    @Test func recordsBelongToTheirVehicleInItsCurrency() throws {
        let container = try MotloStore.container(inMemory: true)
        let vehicle = Vehicle(plate: "34 MTL 026", make: "Fiat", countryCode: "TR")
        container.mainContext.insert(vehicle)

        let fuel = VehicleRecord.expense(.fuel, amountMinor: 215_000, on: .now, vehicle: vehicle)
        #expect(fuel.vehicle === vehicle)
        #expect(fuel.currencyCode == "TRY")
        #expect(vehicle.records?.count == 1)
        #expect(vehicle.spending(since: .distantPast) == 215_000)
    }

    @Test func recordsRoundTripAndDriveDueItems() throws {
        let container = try MotloStore.container(inMemory: true)
        let context = container.mainContext

        let vehicle = Vehicle(plate: "34 MTL 026", make: "Fiat", countryCode: "TR")
        vehicle.model = "Egea"
        context.insert(vehicle)
        _ = VehicleRecord.insurance(.liability, from: .now - 340 * day, until: .now + 20 * day, vehicle: vehicle)
        _ = VehicleRecord.maintenance([.engineOil, .oilFilter], on: .now, mileage: 40_000, vehicle: vehicle)
        try context.save()

        let stored = try #require(try context.fetch(FetchDescriptor<Vehicle>()).first)
        #expect(stored.displayName == "Fiat Egea")
        #expect(stored.records?.count == 2)
        #expect(stored.records?.first { $0.kind == .maintenance }?.maintenanceItems == [.engineOil, .oilFilter])

        let due = stored.dueItems()
        let insurance = try #require(due.first { $0.subject == .obligation(.insurance, .liability) })
        #expect(insurance.status == .soon)
        #expect(due.contains { $0.subject == .maintenance(.engineOil) && $0.dueDistance == 55_000 })
    }

    @Test func deletingVehicleCascades() throws {
        let container = try MotloStore.container(inMemory: true)
        let context = container.mainContext
        let vehicle = Vehicle(plate: "06 ABC 4521", make: "Honda", countryCode: "TR")
        context.insert(vehicle)
        _ = VehicleRecord.inspection(on: .now, validUntil: .now + 730 * day, vehicle: vehicle)
        try context.save()

        context.delete(vehicle)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<VehicleRecord>()) == 0)
    }

    @Test func serviceMileageCountsAsOdometerReading() throws {
        let container = try MotloStore.container(inMemory: true)
        let context = container.mainContext
        let vehicle = Vehicle(plate: "34 MTL 026", make: "Fiat", countryCode: "TR")
        context.insert(vehicle)

        // One service with mileage and one reading are enough for an estimate.
        _ = VehicleRecord.maintenance([.engineOil], on: .now - 60 * day, mileage: 40_000, vehicle: vehicle)
        _ = OdometerReading(value: 43_000, date: .now, vehicle: vehicle)
        try context.save()

        let oil = try #require(vehicle.dueItems().first { $0.subject == .maintenance(.engineOil) })
        #expect(oil.distanceLeft == 12_000)
        #expect(oil.estimatedDistanceDate != nil)
    }

    @Test func copyStoreCarriesOverTheStoreAndItsSidecars() throws {
        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fileManager.removeItem(at: root) }
        let source = root.appendingPathComponent("source")
        let destination = root.appendingPathComponent("destination")
        try fileManager.createDirectory(at: source, withIntermediateDirectories: true)
        try Data("main".utf8).write(to: source.appendingPathComponent("default.store"))
        try Data("wal".utf8).write(to: source.appendingPathComponent("default.store-wal"))

        MotloStore.copyStore(named: "default.store", from: source, to: destination, fileManager: fileManager)

        #expect(try Data(contentsOf: destination.appendingPathComponent("default.store")) == Data("main".utf8))
        #expect(try Data(contentsOf: destination.appendingPathComponent("default.store-wal")) == Data("wal".utf8))
        #expect(!fileManager.fileExists(atPath: destination.appendingPathComponent("default.store-shm").path))
    }

    @Test func copyStoreDoesNothingWithoutASource() throws {
        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fileManager.removeItem(at: root) }
        let destination = root.appendingPathComponent("destination")

        MotloStore.copyStore(named: "default.store", from: root.appendingPathComponent("empty"),
                             to: destination, fileManager: fileManager)

        #expect(!fileManager.fileExists(atPath: destination.path))
    }

    @Test func recordDocumentsBelongToTheVehicleAndGoWithTheRecord() throws {
        let container = try MotloStore.container(inMemory: true)
        let context = container.mainContext
        let vehicle = Vehicle(plate: "34 MTL 026", make: "Fiat", countryCode: "TR")
        context.insert(vehicle)
        let policy = VehicleRecord.insurance(.liability, from: .now, until: .now + 365 * day, vehicle: vehicle)
        let file = VehicleDocument(kind: .insurancePolicy, data: Data("%PDF".utf8), record: policy)
        try context.save()
        #expect(file.vehicle === vehicle)
        #expect(vehicle.documents?.count == 1)

        context.delete(policy)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<VehicleDocument>()) == 0)
        #expect(vehicle.documents?.isEmpty == true)
    }
}
