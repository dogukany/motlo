import Foundation
import MotloDomain
import Testing

@Suite("Due items")
struct DueItemTests {
    let now = Fixture.date("2026-09-18")

    func item(_ obligation: ObligationSnapshot, now: Date? = nil, calendar: Calendar = Fixture.calendar) -> DueItem? {
        DueCalculator.item(for: obligation, now: now ?? self.now, calendar: calendar)
    }

    @Test func theFurthestRenewalSetsTheDate() throws {
        let obligation = Fixture.obligation(renewals: [
            Fixture.renewal("2024-10-01", "2025-10-01"),
            Fixture.renewal("2025-10-01", "2026-10-01"),
        ])
        let due = try #require(item(obligation))
        #expect(Fixture.day(due.date) == "2026-10-01")
        #expect(Fixture.day(due.periodStart) == "2025-10-01")
    }

    @Test func anOlderRenewalEnteredLaterDoesNotPullTheDateBack() throws {
        let obligation = Fixture.obligation(renewals: [
            Fixture.renewal("2025-10-01", "2026-10-01"),
            Fixture.renewal("2023-10-01", "2024-10-01"),
        ])
        #expect(Fixture.day(try #require(item(obligation)).date) == "2026-10-01")
    }

    @Test func withoutRenewalsTheSetupDateCountsForAYear() throws {
        let due = try #require(item(Fixture.obligation(setup: "2027-03-01")))
        #expect(Fixture.day(due.date) == "2027-03-01")
        #expect(Fixture.day(due.periodStart) == "2026-03-01")
    }

    @Test func withNeitherItWaitsForADate() {
        #expect(item(Fixture.obligation()) == nil)
    }

    @Test func anUntrackedObligationIsLeftOut() {
        let untracked = Fixture.obligation(setup: "2026-12-01", tracked: false)
        #expect(item(untracked) == nil)
        #expect(DueCalculator.items(for: [untracked], now: now, calendar: Fixture.calendar).isEmpty)
    }

    @Test func thirtyDaysOutIsSoon() throws {
        #expect(try #require(item(Fixture.obligation(setup: "2026-10-18"))).status == .soon)
        #expect(try #require(item(Fixture.obligation(setup: "2026-10-19"))).status == .upcoming)
    }

    @Test func todayIsSoonAndYesterdayIsOverdue() throws {
        let today = try #require(item(Fixture.obligation(setup: "2026-09-18")))
        #expect(today.status == .soon)
        #expect(today.remaining == .today)
        let yesterday = try #require(item(Fixture.obligation(setup: "2026-09-17")))
        #expect(yesterday.status == .overdue)
        #expect(yesterday.daysLeft == -1)
        #expect(yesterday.remaining == .overdue(days: 1))
    }

    @Test func remainingReadsInDaysThenMonths() throws {
        func remaining(_ day: String) throws -> Remaining {
            try #require(item(Fixture.obligation(setup: day))).remaining
        }
        #expect(try remaining("2026-09-19") == .tomorrow)
        #expect(try remaining("2026-09-20") == .days(2))
        #expect(try remaining("2026-10-18") == .days(30))
        #expect(try remaining("2026-10-19") == .months(1))
        #expect(try remaining("2027-03-17") == .months(5))
        #expect(try remaining("2027-03-18") == .months(6))
    }

    @Test func daysCountFromLocalMidnight() throws {
        let lateEvening = Fixture.calendar.date(bySettingHour: 23, minute: 30, second: 0, of: now)!
        let due = try #require(item(Fixture.obligation(setup: "2026-09-19"), now: lateEvening))
        #expect(due.daysLeft == 1)
        #expect(due.remaining == .tomorrow)
    }

    @Test func daylightSavingDoesNotChangeTheCount() throws {
        let newYork = Fixture.calendar(in: "America/New_York")
        func daysLeft(from start: String, to end: String) throws -> Int {
            let noon = newYork.date(bySettingHour: 12, minute: 0, second: 0, of: Fixture.date(start, in: newYork))!
            let obligation = ObligationSnapshot(id: UUID(), vehicleID: Fixture.vehicleID, category: .tax,
                                                isTracked: true, createdAt: noon,
                                                setupDueDate: Fixture.date(end, in: newYork), renewals: [])
            return try #require(item(obligation, now: noon, calendar: newYork)).daysLeft
        }
        #expect(try daysLeft(from: "2026-03-07", to: "2026-03-09") == 2)   // clocks go forward on the 8th
        #expect(try daysLeft(from: "2026-10-31", to: "2026-11-02") == 2)   // and back on 1 November
    }

    @Test func elapsedIsTheShareOfThePeriodGone() throws {
        let halfway = try #require(item(Fixture.obligation(setup: "2027-03-18")))
        #expect(abs(halfway.elapsed - 184.0 / 365.0) < 0.01)
        #expect(try #require(item(Fixture.obligation(setup: "2026-09-01"))).elapsed == 1)
        let notStarted = Fixture.obligation(.insurance, renewals: [Fixture.renewal("2026-10-01", "2027-10-01")])
        #expect(try #require(item(notStarted)).elapsed == 0)
    }

    @Test func nearestFirstThenTheOlderItem() {
        let later = Fixture.obligation(setup: "2026-12-01", created: "2025-02-01")
        let nearest = Fixture.obligation(setup: "2026-10-01", created: "2025-03-01")
        let sameDayOlder = Fixture.obligation(setup: "2026-12-01", created: "2025-01-01")
        let items = DueCalculator.items(for: [later, nearest, sameDayOlder], now: now, calendar: Fixture.calendar)
        #expect(items.map(\.obligationID) == [nearest.id, sameDayOlder.id, later.id])
    }

    @Test func aBackfilledOlderPeriodDoesNotOverrideTheSetupDate() throws {
        // Set up to end in March 2027, then last year's policy logged for its history.
        let policy = Fixture.obligation(.insurance, setup: "2027-03-01",
                                        renewals: [Fixture.renewal("2025-03-01", "2026-03-01")])
        let due = try #require(item(policy))
        #expect(Fixture.day(due.date) == "2027-03-01")
        #expect(Fixture.day(due.periodStart) == "2026-03-01")
        #expect(due.status == .upcoming)
    }
}
