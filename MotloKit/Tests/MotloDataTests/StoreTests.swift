import Foundation
import MotloData
import MotloDomain
import SwiftData
import Testing

struct StoreTests {
    private let container: ModelContainer
    private var context: ModelContext { container.mainContext }

    init() throws {
        container = try MotloStore.container(cloud: false, inMemory: true)
    }

    private func vehicle(make: String = "Toyota", createdAt: TimeInterval = 0) -> Vehicle {
        let vehicle = Vehicle(make: make, currencyCode: "EUR")
        vehicle.createdAt = Date(timeIntervalSince1970: createdAt)
        context.insert(vehicle)
        return vehicle
    }

    @discardableResult
    private func expense(_ amount: Int, on day: Int, of vehicle: Vehicle,
                         category: ExpenseCategory = .fuel, odometer: Int? = nil) -> Expense {
        let date = Date(timeIntervalSince1970: TimeInterval(day) * 86_400)
        let expense = Expense(category: category, amountMinor: amount, date: date, vehicle: vehicle)
        expense.odometer = odometer
        context.insert(expense)
        return expense
    }

    @Test func displayNamePrefersNicknameThenMakeAndModelThenPlate() {
        let car = vehicle(make: "")
        car.plate = " 34 ABC 123 "
        #expect(car.displayName == "34 ABC 123")

        car.make = "Toyota"
        car.model = "Corolla"
        #expect(car.displayName == "Toyota Corolla")
        #expect(car.subtitle.isEmpty)

        car.nickname = "Beyaz"
        car.modelYear = 2019
        #expect(car.displayName == "Beyaz")
        #expect(car.subtitle == "Toyota Corolla · 2019")
    }

    @Test func expensesSortNewestFirstAndBecomeEntries() throws {
        let car = vehicle()
        expense(1000, on: 1, of: car)
        let latest = expense(2550, on: 3, of: car, category: .maintenance)
        expense(450, on: 2, of: car)
        try context.save()

        #expect(car.sortedExpenses.first === latest)
        #expect(car.sortedExpenses.map(\.amountMinor) == [2550, 450, 1000])
        #expect(Spending.totals(car.spending) == ["EUR": 4000])
        #expect(latest.entry.category == .maintenance)
        #expect(latest.entry.currencyCode == "EUR")
    }

    @Test func currencyIsFixedOnceThereAreExpenses() throws {
        let car = vehicle()
        #expect(car.canChangeCurrency)
        expense(100, on: 1, of: car)
        try context.save()
        #expect(!car.canChangeCurrency)
    }

    @Test func deletingAVehicleDeletesItsExpenses() throws {
        let car = vehicle()
        let other = vehicle(make: "Honda")
        expense(100, on: 1, of: car)
        expense(200, on: 2, of: car)
        expense(300, on: 3, of: other)
        try context.save()

        context.delete(car)
        try context.save()

        let left = try context.fetch(FetchDescriptor<Expense>())
        #expect(left.map(\.amountMinor) == [300])
    }

    @Test func unknownCategoryReadsAsOther() {
        let car = vehicle()
        let entry = expense(100, on: 1, of: car)
        entry.categoryRaw = "spaceship"
        #expect(entry.category == .other)
    }

    @Test func aReceiptIsKeptWithItsExpense() throws {
        let car = vehicle()
        let entry = expense(100, on: 1, of: car)
        entry.receipt = Data([0xFF, 0xD8, 0xFF, 0xD9])
        try context.save()

        let stored = try #require(try context.fetch(FetchDescriptor<Expense>()).first)
        #expect(stored.receipt == Data([0xFF, 0xD8, 0xFF, 0xD9]))
    }

    @Test func expenseReadingsMoveTheVehicleForward() throws {
        let car = vehicle()
        car.odometer = 48_000
        car.noteReading(48_213)
        #expect(car.odometer == 48_213)
        car.noteReading(47_900)
        #expect(car.odometer == 48_213)

        expense(100, on: 1, of: car, odometer: 47_900)
        expense(100, on: 5, of: car)
        expense(100, on: 3, of: car, odometer: 48_213)
        try context.save()
        #expect(car.lastReadingDate == Date(timeIntervalSince1970: 3 * 86_400))
    }

    @Test func selectedFallsBackToTheFirstVehicle() {
        let first = vehicle(createdAt: 1)
        let second = vehicle(make: "Honda", createdAt: 2)
        let garage = [first, second]
        #expect(garage.selected(second.id.uuidString) === second)
        #expect(garage.selected(UUID().uuidString) === first)
        #expect(garage.selected("") === first)
        #expect([Vehicle]().selected(first.id.uuidString) == nil)
    }

    @Test func lockFollowsPositionInTheGarage() {
        let first = vehicle(createdAt: 1)
        let second = vehicle(make: "Honda", createdAt: 2)
        #expect(![first, second].isLocked(first, isPro: false))
        #expect([first, second].isLocked(second, isPro: false))
        #expect(![first, second].isLocked(second, isPro: true))
        // The oldest one gone, the next one becomes the free vehicle.
        #expect(![second].isLocked(second, isPro: false))
    }
}
