import Foundation
import MotloDomain
import Testing

@Suite("Mileage history")
struct OdometerHistoryTests {
    let now = Fixture.date("2026-09-18")
    let history = OdometerHistory([
        OdometerSnapshot(date: Fixture.date("2026-06-18"), value: 42_000),
        OdometerSnapshot(date: Fixture.date("2026-09-16"), value: 48_250),
    ], calendar: Fixture.calendar)

    @Test func theLatestEntryIsWhatRemindersUse() {
        #expect(history.latest?.value == 48_250)
    }

    @Test func dailyAverage() throws {
        let perDay = try #require(history.dailyDistance(now: now))
        #expect(abs(perDay - 69.44) < 0.01)
    }

    @Test func projectionFillsInTheDaysSinceTheLastEntry() {
        #expect(history.projected(now: now) == 48_389)
    }

    @Test func oneEntryProjectsToItself() {
        let single = OdometerHistory([OdometerSnapshot(date: Fixture.date("2026-09-16"), value: 48_250)],
                                     calendar: Fixture.calendar)
        #expect(single.dailyDistance(now: now) == nil)
        #expect(single.projected(now: now) == 48_250)
    }

    @Test func entriesLessThanAWeekApartGiveNoAverage() {
        let close = OdometerHistory([
            OdometerSnapshot(date: Fixture.date("2026-09-12"), value: 48_000),
            OdometerSnapshot(date: Fixture.date("2026-09-16"), value: 48_250),
        ], calendar: Fixture.calendar)
        #expect(close.dailyDistance(now: now) == nil)
    }

    @Test func emptyHistoryKnowsNothing() {
        let empty = OdometerHistory([], calendar: Fixture.calendar)
        #expect(empty.latest == nil)
        #expect(empty.projected(now: now) == nil)
    }
}

@Suite("Distance units")
struct DistanceUnitTests {
    @Test func kilometresPassThrough() {
        #expect(DistanceUnit.kilometers.value(kilometers: 48_250) == 48_250)
        #expect(DistanceUnit.kilometers.kilometers(from: 48_250) == 48_250)
    }

    @Test func milesConvertBothWays() {
        #expect(DistanceUnit.miles.value(kilometers: 100) == 62)
        #expect(DistanceUnit.miles.kilometers(from: 62) == 100)
        #expect(DistanceUnit.miles.value(kilometers: 48_250) == 29_981)
    }

    @Test func aTypedDistanceSurvivesTheRoundTrip() {
        // What the owner typed comes back as the same number, whatever is stored.
        for unit in DistanceUnit.allCases {
            for value in [1, 999, 15_000, 250_000] {
                #expect(unit.value(kilometers: unit.kilometers(from: value)) == value)
            }
        }
    }
}
