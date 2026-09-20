import Foundation
import MotloDomain
import Testing

/// Dates from strings, in a fixed time zone.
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

    static let vehicleID = UUID()

    static func reminder(_ kind: ReminderKind = .inspection, coverage: InsuranceCoverage? = nil,
                         due: String? = nil, target: Int? = nil, done: Bool = false) -> ReminderSnapshot {
        ReminderSnapshot(id: UUID(), vehicleID: vehicleID, kind: kind, coverage: coverage,
                         dueDate: due.map(date), targetMileage: target, isDone: done)
    }
}

@Suite("Due status")
struct DueStatusTests {
    let calculator = DueCalculator(calendar: Fixture.calendar)
    let now = Fixture.date("2026-09-18")

    func evaluate(_ reminder: ReminderSnapshot, mileage: Int? = nil) -> DueEvaluation? {
        calculator.evaluate(reminder, mileage: mileage, now: now)
    }

    @Test func aDistantDateIsUpcoming() throws {
        let evaluation = try #require(evaluate(Fixture.reminder(due: "2027-03-01")))
        #expect(evaluation.status == .upcoming)
        #expect(evaluation.daysLeft == 164)
        #expect(evaluation.distanceLeft == nil)
    }

    @Test func thirtyDaysOutIsSoon() throws {
        #expect(try #require(evaluate(Fixture.reminder(due: "2026-10-18"))).status == .soon)
        #expect(try #require(evaluate(Fixture.reminder(due: "2026-10-19"))).status == .upcoming)
    }

    @Test func todayIsStillSoon() throws {
        let evaluation = try #require(evaluate(Fixture.reminder(due: "2026-09-18")))
        #expect(evaluation.status == .soon)
        #expect(evaluation.daysLeft == 0)
    }

    @Test func yesterdayIsOverdue() throws {
        let evaluation = try #require(evaluate(Fixture.reminder(due: "2026-09-17")))
        #expect(evaluation.status == .overdue)
        #expect(evaluation.daysLeft == -1)
    }

    @Test func mileageIsMeasuredAgainstTheLatestReading() throws {
        let reminder = Fixture.reminder(.maintenance, target: 60_000)
        #expect(try #require(evaluate(reminder, mileage: 48_000)).status == .upcoming)
        #expect(try #require(evaluate(reminder, mileage: 59_500)).status == .soon)
        #expect(try #require(evaluate(reminder, mileage: 60_000)).status == .overdue)
        #expect(try #require(evaluate(reminder, mileage: 59_500)).distanceLeft == 500)
    }

    @Test func withoutAMileageADistanceReminderSaysNothingYet() throws {
        let evaluation = try #require(evaluate(Fixture.reminder(.maintenance, target: 60_000)))
        #expect(evaluation.status == .upcoming)
        #expect(evaluation.distanceLeft == nil)
    }

    @Test func theMoreUrgentAxisWins() throws {
        let reminder = Fixture.reminder(.maintenance, due: "2027-06-01", target: 50_000)
        #expect(try #require(evaluate(reminder, mileage: 50_100)).status == .overdue)
    }

    @Test func doneAndEmptyRemindersAreNotEvaluated() {
        #expect(evaluate(Fixture.reminder(due: "2026-10-01", done: true)) == nil)
        #expect(evaluate(Fixture.reminder()) == nil)
    }
}

@Suite("Ordering")
struct DueOrderingTests {
    let calculator = DueCalculator(calendar: Fixture.calendar)
    let now = Fixture.date("2026-09-18")

    @Test func mostUrgentFirst() {
        let overdue = Fixture.reminder(.tax, due: "2026-09-01")
        let soon = Fixture.reminder(.insurance, coverage: .liability, due: "2026-10-01")
        let later = Fixture.reminder(.inspection, due: "2027-01-01")
        let evaluations = calculator.evaluate([later, soon, overdue], mileage: nil, now: now)
        #expect(evaluations.map(\.reminder.kind) == [.tax, .insurance, .inspection])
    }

    @Test func doneRemindersDropOut() {
        let open = Fixture.reminder(.tax, due: "2026-12-01")
        let done = Fixture.reminder(.inspection, due: "2026-10-01", done: true)
        #expect(calculator.evaluate([done, open], mileage: nil, now: now).map(\.id) == [open.id])
    }

    @Test func distanceOnlyRemindersSortAmongDatedOnes() {
        let nearByDistance = Fixture.reminder(.maintenance, target: 48_500)   // 500 km away
        let farByDate = Fixture.reminder(.tax, due: "2027-01-01")
        let evaluations = calculator.evaluate([farByDate, nearByDistance], mileage: 48_000, now: now)
        #expect(evaluations.first?.id == nearByDistance.id)
    }
}
