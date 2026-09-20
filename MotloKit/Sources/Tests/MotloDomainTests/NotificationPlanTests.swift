import Foundation
import MotloDomain
import Testing

@Suite("Notification plan")
struct NotificationPlanTests {
    let now = Fixture.date("2026-09-18")

    func plan(_ reminders: [ReminderSnapshot], minutes: Int = 9 * 60) -> [PlannedNotification] {
        NotificationPlan.plan(for: reminders, now: now, minutes: minutes, calendar: Fixture.calendar)
    }

    @Test func oneAlertPerLeadTime() throws {
        let reminder = Fixture.reminder(due: "2026-12-01")
        let notifications = plan([reminder])
        #expect(notifications.map(\.daysBefore) == [30, 7, 1, 0])
        #expect(notifications.map { Fixture.day($0.date) } == ["2026-11-01", "2026-11-24", "2026-11-30", "2026-12-01"])
        #expect(notifications.allSatisfy { $0.reminderIDs == [reminder.id] })
    }

    @Test func alertsUseTheOwnersTimeOfDay() throws {
        let fire = try #require(plan([Fixture.reminder(due: "2026-12-01")], minutes: 20 * 60 + 30).first?.date)
        let time = Fixture.calendar.dateComponents([.hour, .minute], from: fire)
        #expect(time.hour == 20)
        #expect(time.minute == 30)
    }

    @Test func alertsInThePastAreSkipped() {
        // 30 and 7 days before have already gone by; only the last two are left.
        #expect(plan([Fixture.reminder(due: "2026-09-19")]).map(\.daysBefore) == [1, 0])
    }

    @Test func datesMoreThanAYearOutAreStillPlanned() throws {
        let notifications = plan([Fixture.reminder(due: "2028-03-15")])
        #expect(notifications.count == 4)
        #expect(Fixture.day(notifications.last?.date) == "2028-03-15")
    }

    @Test func whatFallsTogetherArrivesTogether() throws {
        let insurance = Fixture.reminder(.insurance, coverage: .liability, due: "2026-12-01")
        let tax = Fixture.reminder(.tax, due: "2026-12-01")
        let notifications = plan([insurance, tax])
        #expect(notifications.count == 4)
        #expect(Set(try #require(notifications.first).reminderIDs) == [insurance.id, tax.id])
    }

    @Test func differentVehiclesAreNotMerged() {
        let mine = Fixture.reminder(.tax, due: "2026-12-01")
        let theirs = ReminderSnapshot(id: UUID(), vehicleID: UUID(), kind: .tax, dueDate: Fixture.date("2026-12-01"))
        #expect(plan([mine, theirs]).count == 8)
    }

    @Test func distanceOnlyRemindersHaveNothingToFireOn() {
        #expect(plan([Fixture.reminder(.maintenance, target: 60_000)]).isEmpty)
    }

    @Test func doneRemindersAreSilent() {
        #expect(plan([Fixture.reminder(due: "2026-12-01", done: true)]).isEmpty)
    }

    @Test func onlyTheNearestSixtyFourAreKept() {
        let reminders = (0..<40).map { index in
            ReminderSnapshot(id: UUID(), vehicleID: UUID(), kind: .tax,
                             dueDate: Fixture.calendar.date(byAdding: .day, value: 60 + index * 10, to: now))
        }
        let notifications = NotificationPlan.plan(for: reminders, now: now, calendar: Fixture.calendar)
        #expect(notifications.count == NotificationPlan.limit)
        #expect(notifications == notifications.sorted { $0.date < $1.date })
    }
}
