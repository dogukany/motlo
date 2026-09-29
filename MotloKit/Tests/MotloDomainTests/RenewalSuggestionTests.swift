import Foundation
import MotloDomain
import Testing

@Suite("Renewal suggestion")
struct RenewalSuggestionTests {
    let now = Fixture.date("2026-09-18")

    func draft(_ obligation: ObligationSnapshot) -> RenewalDraft {
        RenewalSuggestion.draft(for: obligation, now: now, calendar: Fixture.calendar)
    }

    @Test func theLastPeriodRepeats() {
        let yearly = draft(Fixture.obligation(renewals: [Fixture.renewal("2025-09-10", "2026-09-10")]))
        #expect(yearly.period == .months(12))
        #expect(yearly.isRepeatedPeriod)
        #expect(Fixture.day(yearly.start) == "2026-09-18")
        #expect(Fixture.day(yearly.end) == "2027-09-18")

        let everyTwoYears = draft(Fixture.obligation(renewals: [Fixture.renewal("2024-09-10", "2026-09-10")]))
        #expect(everyTwoYears.period == .months(24))
        #expect(Fixture.day(everyTwoYears.end) == "2028-09-18")

        let halfYearly = draft(Fixture.obligation(.tax, renewals: [Fixture.renewal("2026-03-01", "2026-09-01")]))
        #expect(halfYearly.period == .months(6))
        #expect(Fixture.day(halfYearly.end) == "2027-03-18")
    }

    @Test func aYearFromTheLeapDayIsStillAYear() {
        let policy = Fixture.obligation(.insurance, renewals: [Fixture.renewal("2024-02-29", "2025-02-28")])
        let next = draft(policy)
        #expect(next.period == .months(12))
        #expect(Fixture.day(next.start) == "2025-02-28")
        #expect(Fixture.day(next.end) == "2026-02-28")
    }

    @Test func anOddLengthIsKeptInDays() {
        let odd = draft(Fixture.obligation(.other, renewals: [Fixture.renewal("2026-01-01", "2026-04-15")]))
        #expect(odd.period == .days(104))
        #expect(Fixture.day(odd.end) == "2026-12-31")
    }

    @Test func withoutAPreviousPeriodItIsAYear() {
        let first = draft(Fixture.obligation(setup: "2026-11-05"))
        #expect(first.period == .months(12))
        #expect(!first.isRepeatedPeriod)
        #expect(Fixture.day(first.start) == "2026-09-18")
        #expect(Fixture.day(first.end) == "2027-09-18")
    }

    @Test func insuranceStartsWhereTheOldPolicyEnds() {
        let renewed = draft(Fixture.obligation(.insurance, renewals: [Fixture.renewal("2025-10-10", "2026-10-10")]))
        #expect(Fixture.day(renewed.start) == "2026-10-10")
        #expect(Fixture.day(renewed.end) == "2027-10-10")

        let fromSetup = draft(Fixture.obligation(.insurance, setup: "2026-11-05"))
        #expect(Fixture.day(fromSetup.start) == "2026-11-05")
        #expect(Fixture.day(fromSetup.end) == "2027-11-05")
    }

    @Test func everythingElseStartsToday() {
        let tax = draft(Fixture.obligation(.tax, renewals: [Fixture.renewal("2025-10-10", "2026-10-10")]))
        #expect(Fixture.day(tax.start) == "2026-09-18")
    }

    @Test func theProviderComesFromTheCurrentPeriod() {
        let policy = Fixture.obligation(.insurance, renewals: [
            Fixture.renewal("2025-10-10", "2026-10-10", provider: "Anadolu Sigorta"),
            Fixture.renewal("2024-10-10", "2025-10-10", provider: "Axa"),
        ])
        #expect(draft(policy).providerName == "Anadolu Sigorta")
        #expect(draft(Fixture.obligation()).providerName == nil)
    }

    @Test func theEndFollowsANewStart() {
        let inspection = Fixture.obligation(renewals: [Fixture.renewal("2024-09-10", "2026-09-10")])
        let end = RenewalSuggestion.end(from: Fixture.date("2026-12-01"), for: inspection, calendar: Fixture.calendar)
        #expect(Fixture.day(end) == "2028-12-01")
    }

    @Test func aDraftAlwaysEndsAfterItStarts() {
        let cases = [
            Fixture.obligation(),
            Fixture.obligation(.insurance, setup: "2026-01-01"),
            Fixture.obligation(.tax, renewals: [Fixture.renewal("2026-09-18", "2026-09-18")]),
        ]
        for obligation in cases {
            let next = draft(obligation)
            #expect(next.end > next.start)
        }
    }

    @Test func theDraftsDaysSurviveATimeZoneChange() {
        // Drafted in Istanbul, read after flying to London: still the same days.
        let london = Fixture.calendar(in: "Europe/London")
        let policy = Fixture.obligation(.insurance, renewals: [Fixture.renewal("2025-10-10", "2026-10-10")])
        let next = draft(policy)
        #expect(Fixture.day(next.start, in: london) == "2026-10-10")
        #expect(Fixture.day(next.end, in: london) == "2027-10-10")
        let moved = RenewalSuggestion.end(from: Fixture.date("2026-12-01"), for: policy, calendar: Fixture.calendar)
        #expect(Fixture.day(moved, in: london) == "2027-12-01")
    }
}
