import Foundation
import MotloData
import MotloDomain
import SwiftData
import Testing

@Suite("Depo")
struct MotloStoreTests {
    @Test func vehicleTakesCountryDefaults() throws {
        // SwiftData, kapsayıcısı yüklenmemiş bir modeli oluşturmaya izin vermez.
        let container = try MotloStore.container(inMemory: true)
        let vehicle = Vehicle(plate: "34 MTL 026", make: "Fiat", countryCode: "gb")
        container.mainContext.insert(vehicle)
        #expect(vehicle.countryCode == "GB")
        #expect(vehicle.distanceUnit == .miles)
        #expect(vehicle.currencyCode == "GBP")
    }

    @Test func recordsRoundTripAndDriveDueItems() throws {
        let container = try MotloStore.container(inMemory: true)
        let context = container.mainContext

        let vehicle = Vehicle(plate: "34 MTL 026", make: "Fiat", countryCode: "TR")
        vehicle.model = "Egea"
        context.insert(vehicle)

        let policy = VehicleRecord(kind: .insurance, date: .now.addingTimeInterval(-340 * 86_400))
        policy.coverage = .liability
        policy.expiryDate = .now.addingTimeInterval(20 * 86_400)
        policy.vehicle = vehicle

        let service = VehicleRecord(kind: .maintenance)
        service.items = [.engineOil, .oilFilter]
        service.mileage = 40_000
        service.vehicle = vehicle
        try context.save()

        let stored = try #require(try context.fetch(FetchDescriptor<Vehicle>()).first)
        #expect(stored.displayName == "Fiat Egea")
        #expect(stored.records?.count == 2)
        #expect(stored.records?.first { $0.kind == .maintenance }?.items == [.engineOil, .oilFilter])

        let due = stored.dueItems()
        let insurance = try #require(due.first { $0.subject == .obligation(.insurance, .liability) })
        #expect(insurance.status == .soon)
        #expect(due.contains { $0.subject == .maintenance(.engineOil) && $0.dueDistance == 55_000 })
    }

    @Test func deletingVehicleCascades() throws {
        let container = try MotloStore.container(inMemory: true)   // context kapsayıcıdan uzun yaşayamaz
        let context = container.mainContext
        let vehicle = Vehicle(plate: "06 ABC 4521", make: "Honda", countryCode: "TR")
        context.insert(vehicle)
        let record = VehicleRecord(kind: .inspection)
        record.vehicle = vehicle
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

        // Km yalnızca servis kaydında ve bir km girişinde var; ikisi birlikte tahmin verir.
        let service = VehicleRecord(kind: .maintenance, date: .now.addingTimeInterval(-60 * 86_400))
        service.items = [.engineOil]
        service.mileage = 40_000
        service.vehicle = vehicle
        let reading = OdometerReading(value: 43_000)
        reading.vehicle = vehicle
        try context.save()

        let oil = try #require(vehicle.dueItems().first { $0.subject == .maintenance(.engineOil) })
        #expect(oil.distanceLeft == 12_000)
        #expect(oil.estimatedDistanceDate != nil)
    }

    @Test func deletingRecordDeletesItsDocuments() throws {
        let container = try MotloStore.container(inMemory: true)
        let context = container.mainContext
        let vehicle = Vehicle(plate: "34 MTL 026", make: "Fiat", countryCode: "TR")
        context.insert(vehicle)
        let policy = VehicleRecord(kind: .insurance)
        policy.vehicle = vehicle
        let file = VehicleDocument(kind: .insurancePolicy, data: Data([0x25, 0x50, 0x44, 0x46]))
        file.vehicle = vehicle
        file.record = policy
        try context.save()

        context.delete(policy)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<VehicleDocument>()) == 0)
        #expect(vehicle.documents?.isEmpty == true)
    }
}
