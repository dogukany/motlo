import Foundation
import MotloDomain
import Testing

@Suite("Obligation notifications")
struct ObligationNotificationTests {
    let now = Fixture.date("2026-09-18")

    func vehicle(_ obligations: ObligationSnapshot..., id: UUID = Fixture.vehicleID) -> VehicleDueSnapshot {
        VehicleDueSnapshot(vehicleID: id, items: DueCalculator.items(for: obligations, now: now, calendar: Fixture.calendar))
    }

    func plan(_ vehicles: [VehicleDueSnapshot], at minutes: Int = 9 * 60) -> [PlannedNotification] {
        NotificationPlan.plan(for: vehicles, at: minutes, now: now, calendar: Fixture.calendar)
    }

    @Test func thirtySevenAndOneDaysBeforeAndTheDayItself() {
        let obligation = Fixture.obligation(setup: "2026-12-01")
        let notifications = plan([vehicle(obligation)])
        #expect(notifications.map(\.daysBefore) == [30, 7, 1, 0])
        #expect(notifications.map { Fixture.day($0.date) } == ["2026-11-01", "2026-11-24", "2026-11-30", "2026-12-01"])
        #expect(notifications.allSatisfy { $0.obligationIDs == [obligation.id] && $0.vehicleID == Fixture.vehicleID })
    }

    @Test func theOwnersTimeOfDay() throws {
        let fire = try #require(plan([vehicle(Fixture.obligation(setup: "2026-12-01"))], at: 20 * 60 + 30).first?.date)
        let time = Fixture.calendar.dateComponents([.hour, .minute], from: fire)
        #expect(time.hour == 20)
        #expect(time.minute == 30)
    }

    @Test func momentsThatHavePassedAreSkipped() {
        #expect(plan([vehicle(Fixture.obligation(setup: "2026-09-19"))]).map(\.daysBefore) == [1, 0])
    }

    @Test func whatFallsOnTheSameDayArrivesTogether() throws {
        let policy = Fixture.obligation(.insurance, setup: "2026-12-01", created: "2025-01-01")
        let tax = Fixture.obligation(.tax, setup: "2026-12-01", created: "2025-02-01")
        let notifications = plan([vehicle(policy, tax)])
        #expect(notifications.count == 4)
        #expect(try #require(notifications.first).obligationIDs == [policy.id, tax.id])
    }

    @Test func differentVehiclesStayApart() {
        let other = UUID()
        let mine = vehicle(Fixture.obligation(.tax, setup: "2026-12-01"))
        let theirs = vehicle(Fixture.obligation(.tax, setup: "2026-12-01", vehicle: other), id: other)
        #expect(plan([mine, theirs]).count == 8)
    }

    @Test func untrackedAndUndatedObligationsAreSilent() {
        let quiet = vehicle(Fixture.obligation(setup: "2026-12-01", tracked: false), Fixture.obligation())
        #expect(plan([quiet]).isEmpty)
    }

    @Test func idsAreStable() {
        let fleet = [vehicle(Fixture.obligation(setup: "2026-12-01"))]
        #expect(plan(fleet).map(\.id) == plan(fleet).map(\.id))
    }

    @Test func onlyTheNearestSixtyFour() {
        let fleet = (0..<40).map { index in
            let id = UUID()
            let due = Fixture.day(Fixture.calendar.date(byAdding: .day, value: 60 + index * 10, to: now))!
            return vehicle(Fixture.obligation(setup: due, vehicle: id), id: id)
        }
        let notifications = plan(fleet)
        #expect(notifications.count == NotificationPlan.limit)
        #expect(notifications == notifications.sorted { $0.date < $1.date })
    }
}
