import Foundation
import MotloDomain
import Testing

/// Sabit saat dilimi ve takvimle, tarih dizelerinden hesap.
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

@Suite("Km tahmini")
struct DistanceEstimateTests {
    let calculator = DueCalculator(rules: TurkeyRules(), calendar: Fixture.calendar)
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

@Suite("Türkiye yükümlülükleri")
struct TurkeyObligationTests {
    let calculator = DueCalculator(rules: TurkeyRules(), calendar: Fixture.calendar)
    let now = Fixture.date("2026-09-18")
    let egea = VehicleSnapshot(id: UUID(), countryCode: "TR", firstRegistration: Fixture.date("2022-05-12"),
                               trackingStart: Fixture.date("2026-09-01"))

    func item(_ subject: DueSubject, _ items: [DueItem]) throws -> DueItem {
        try #require(items.first { $0.subject == subject })
    }

    @Test func insuranceFollowsPolicyExpiry() throws {
        let records = [
            RecordSnapshot(kind: .insurance, coverage: .liability,
                           date: Fixture.date("2025-10-07"), expiryDate: Fixture.date("2026-10-07")),
            RecordSnapshot(kind: .insurance, coverage: .comprehensive,
                           date: Fixture.date("2026-02-14"), expiryDate: Fixture.date("2027-02-14")),
        ]
        let items = calculator.dueItems(vehicle: egea, records: records, readings: [], now: now)
        let liability = try item(.obligation(.insurance, .liability), items)
        #expect(liability.daysLeft == 19)
        #expect(liability.status == .soon)
        #expect(try item(.obligation(.insurance, .comprehensive), items).status == .ok)
    }

    @Test func inspectionSuggestedFromFirstRegistration() throws {
        // 2022 tescil → 2025 ilk muayene (takipten önce) → 2027.
        let inspection = try item(.obligation(.inspection, nil), calculator.dueItems(vehicle: egea, records: [], readings: [], now: now))
        #expect(Fixture.day(inspection.dueDate) == "2027-05-12")
        #expect(inspection.isSuggestion)
    }

    @Test func inspectionOverdueFromRecord() throws {
        let records = [RecordSnapshot(kind: .inspection, date: Fixture.date("2024-09-11"), expiryDate: Fixture.date("2026-09-11"))]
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
    }

    @Test func unpaidInstallmentAfterTrackingIsOverdue() throws {
        let civic = VehicleSnapshot(id: UUID(), countryCode: "TR", firstRegistration: Fixture.date("2016-03-01"),
                                    trackingStart: Fixture.date("2026-01-10"))
        let paidJanuary = [RecordSnapshot(kind: .tax, date: Fixture.date("2026-01-20"))]
        let tax = try item(.obligation(.tax, nil), calculator.dueItems(vehicle: civic, records: paidJanuary, readings: [], now: now))
        #expect(Fixture.day(tax.dueDate) == "2026-07-31")
        #expect(tax.status == .overdue)
        #expect(!tax.isSuggestion)
    }
}

@Suite("Bakım: hangisi önce gelirse")
struct MaintenanceTests {
    let calculator = DueCalculator(rules: TurkeyRules(), calendar: Fixture.calendar)
    let now = Fixture.date("2026-09-18")
    let vehicle = VehicleSnapshot(id: UUID(), countryCode: "TR", firstRegistration: nil, trackingStart: Fixture.date("2026-09-01"))
    let readings = [
        OdometerSnapshot(date: Fixture.date("2026-06-18"), value: 42_000),
        OdometerSnapshot(date: Fixture.date("2026-09-16"), value: 48_250),
    ]

    @Test func distanceComesBeforeDate() throws {
        let oilChange = RecordSnapshot(kind: .maintenance, date: Fixture.date("2025-12-20"), mileage: 35_250, items: [.engineOil])
        let items = calculator.dueItems(vehicle: vehicle, records: [oilChange], readings: readings, now: now)
        let oil = try #require(items.first { $0.subject == .maintenance(.engineOil) })
        #expect(oil.dueDistance == 50_250)
        #expect(oil.distanceLeft == 1_861)
        #expect(Fixture.day(oil.dueDate) == "2026-12-20")
        #expect(oil.trigger == .distance)
        #expect(oil.status == .soon)
    }

    @Test func dateOnlyItemWithoutReadings() throws {
        let fluid = RecordSnapshot(kind: .maintenance, date: Fixture.date("2025-01-10"), items: [.brakeFluid])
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
