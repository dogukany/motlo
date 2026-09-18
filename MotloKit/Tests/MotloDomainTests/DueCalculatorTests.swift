import Foundation
import MotloDomain
import Testing

/// Dates from strings, in a fixed time zone.
struct Fixture {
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

@Suite("Distance estimate")
struct DistanceEstimateTests {
    let calculator = DueCalculator(rules: CountryRules(countryCode: "TR"), calendar: Fixture.calendar)
    let now = Fixture.date("2026-09-18")
    let readings = [
        OdometerSnapshot(date: Fixture.date("2026-06-18"), value: 42_000),
        OdometerSnapshot(date: Fixture.date("2026-09-16"), value: 48_250),
    ]

    @Test func dailyAverageFromReadings() throws {
        let perDay = try #require(calculator.dailyDistance(readings, now: now))
        #expect(abs(perDay - 69.44) < 0.01)
    }

    @Test func currentDistanceProjectsFromLastReading() {
        #expect(calculator.currentDistance(readings, now: now) == 48_389)
    }

    @Test func noEstimateFromSingleReading() {
        #expect(calculator.dailyDistance([readings[1]], now: now) == nil)
        #expect(calculator.currentDistance([readings[1]], now: now) == 48_250)
    }

    @Test func noEstimateWhenReadingsAreTooClose() {
        let close = [OdometerSnapshot(date: Fixture.date("2026-09-12"), value: 48_000), readings[1]]
        #expect(calculator.dailyDistance(close, now: now) == nil)
    }
}

@Suite("Turkish obligations")
struct TurkeyObligationTests {
    let calculator = DueCalculator(rules: CountryRules(countryCode: "TR"), calendar: Fixture.calendar)
    let now = Fixture.date("2026-09-18")
    let egea = VehicleSnapshot(id: UUID(), firstRegistration: Fixture.date("2022-05-12"), trackingStart: Fixture.date("2026-09-01"))

    func item(_ subject: DueSubject, _ items: [DueItem]) throws -> DueItem {
        try #require(items.first { $0.subject == subject })
    }

    @Test func insuranceFollowsPolicyExpiry() throws {
        let records = [
            RecordSnapshot(kind: .insurance, coverage: .liability,
                           date: Fixture.date("2025-10-07"), nextDueDate: Fixture.date("2026-10-07")),
            RecordSnapshot(kind: .insurance, coverage: .comprehensive,
                           date: Fixture.date("2026-02-14"), nextDueDate: Fixture.date("2027-02-14")),
        ]
        let items = calculator.dueItems(vehicle: egea, records: records, readings: [], now: now)
        let liability = try item(.obligation(.insurance, .liability), items)
        #expect(liability.daysLeft == 19)
        #expect(liability.status == .soon)
        #expect(try item(.obligation(.insurance, .comprehensive), items).status == .ok)
    }

    @Test func inspectionSuggestedFromFirstRegistration() throws {
        // Registered 2022 → first inspection 2025 (before tracking) → 2027.
        let inspection = try item(.obligation(.inspection, nil), calculator.dueItems(vehicle: egea, records: [], readings: [], now: now))
        #expect(Fixture.day(inspection.dueDate) == "2027-05-12")
        #expect(inspection.isSuggestion)
    }

    @Test func inspectionOverdueFromRecord() throws {
        let records = [RecordSnapshot(kind: .inspection, date: Fixture.date("2024-09-11"), nextDueDate: Fixture.date("2026-09-11"))]
        let items = calculator.dueItems(vehicle: egea, records: records, readings: [], now: now)
        let inspection = try item(.obligation(.inspection, nil), items)
        #expect(inspection.status == .overdue)
        #expect(inspection.daysLeft == -7)
        #expect(items.first?.status == .overdue)
    }

    @Test func taxInstallmentsBeforeTrackingAreNotOverdue() throws {
        let tax = try item(.obligation(.tax, nil), calculator.dueItems(vehicle: egea, records: [], readings: [], now: now))
        #expect(Fixture.day(tax.dueDate) == "2027-01-31")
        #expect(tax.status == .ok)
        #expect(tax.isSuggestion)
    }

    @Test func unpaidInstallmentAfterTrackingIsOverdue() throws {
        let civic = VehicleSnapshot(id: UUID(), firstRegistration: Fixture.date("2016-03-01"), trackingStart: Fixture.date("2026-01-10"))
        let paidJanuary = [RecordSnapshot(kind: .tax, date: Fixture.date("2026-01-20"), nextDueDate: Fixture.date("2026-07-31"))]
        let tax = try item(.obligation(.tax, nil), calculator.dueItems(vehicle: civic, records: paidJanuary, readings: [], now: now))
        #expect(Fixture.day(tax.dueDate) == "2026-07-31")
        #expect(tax.status == .overdue)
        #expect(!tax.isSuggestion)
    }

    @Test func latePaymentCountsForItsOwnInstallment() throws {
        // July's installment paid in August covers July, so January is next.
        let records = [
            RecordSnapshot(kind: .tax, date: Fixture.date("2026-08-15"), nextDueDate: Fixture.date("2027-01-31")),
            RecordSnapshot(kind: .tax, date: Fixture.date("2026-01-20"), nextDueDate: Fixture.date("2026-07-31")),
        ]
        let tax = try item(.obligation(.tax, nil), calculator.dueItems(vehicle: egea, records: records, readings: [], now: now))
        #expect(Fixture.day(tax.dueDate) == "2027-01-31")
    }
}

@Suite("Maintenance: whichever comes first")
struct MaintenanceTests {
    let calculator = DueCalculator(rules: CountryRules(countryCode: "TR"), calendar: Fixture.calendar)
    let now = Fixture.date("2026-09-18")
    let vehicle = VehicleSnapshot(id: UUID(), firstRegistration: nil, trackingStart: Fixture.date("2026-09-01"))
    let readings = [
        OdometerSnapshot(date: Fixture.date("2026-06-18"), value: 42_000),
        OdometerSnapshot(date: Fixture.date("2026-09-16"), value: 48_250),
    ]

    @Test func distanceComesBeforeDate() throws {
        let oilChange = RecordSnapshot(kind: .maintenance, date: Fixture.date("2025-12-20"), mileage: 35_250,
                                       maintenanceItems: [.engineOil])
        let items = calculator.dueItems(vehicle: vehicle, records: [oilChange], readings: readings, now: now)
        let oil = try #require(items.first { $0.subject == .maintenance(.engineOil) })
        #expect(oil.dueDistance == 50_250)
        #expect(oil.distanceLeft == 1_861)
        #expect(Fixture.day(oil.dueDate) == "2026-12-20")
        #expect(oil.trigger == .distance)
        #expect(oil.status == .soon)
    }

    @Test func dateOnlyItemWithoutReadings() throws {
        let fluid = RecordSnapshot(kind: .maintenance, date: Fixture.date("2025-01-10"), maintenanceItems: [.brakeFluid])
        let items = calculator.dueItems(vehicle: vehicle, records: [fluid], readings: [], now: now)
        let brakeFluid = try #require(items.first { $0.subject == .maintenance(.brakeFluid) })
        #expect(Fixture.day(brakeFluid.dueDate) == "2027-01-10")
        #expect(brakeFluid.trigger == .date)
    }

    @Test func untrackedItemsAreNotInvented() {
        let items = calculator.dueItems(vehicle: vehicle, records: [], readings: readings, now: now)
        #expect(!items.contains { if case .maintenance = $0.subject { true } else { false } })
    }
}
