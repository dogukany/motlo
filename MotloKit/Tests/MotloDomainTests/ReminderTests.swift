import Foundation
import MotloDomain
import Testing

@Suite("Reminders")
struct ReminderTests {
    let calculator = DueCalculator(distanceUnit: .kilometers, calendar: Fixture.calendar)
    let now = Fixture.date("2026-09-18")

    func reminders(_ records: [RecordSnapshot], readings: [OdometerSnapshot] = [], now: Date? = nil) -> [Reminder] {
        let now = now ?? self.now
        return calculator.dueItems(vehicleID: UUID(), records: records, readings: readings, now: now)
            .flatMap { $0.reminders(now: now, calendar: Fixture.calendar) }
    }

    let policy = RecordSnapshot(kind: .insurance, coverage: .liability,
                                date: Fixture.date("2025-10-07"), nextDueDate: Fixture.date("2026-10-07"))

    @Test func onlyRemindersStillAheadInTheMorning() {
        // 19 days left: the 30-day reminder has passed.
        let reminders = reminders([policy])
        #expect(reminders.map(\.daysBefore) == [7, 1])
        #expect(reminders.map { Fixture.day($0.date) } == ["2026-09-30", "2026-10-06"])
        #expect(reminders.allSatisfy { Fixture.calendar.component(.hour, from: $0.date) == 9 })
        #expect(reminders.allSatisfy { !$0.isEstimate })
    }

    @Test func reminderLaterTheSameDayIsKept() {
        let early = Fixture.calendar.date(bySettingHour: 8, minute: 0, second: 0, of: Fixture.date("2026-09-30"))!
        #expect(reminders([policy], now: early).map(\.daysBefore) == [7, 1])
        let late = Fixture.calendar.date(bySettingHour: 10, minute: 0, second: 0, of: Fixture.date("2026-09-30"))!
        #expect(reminders([policy], now: late).map(\.daysBefore) == [1])
    }

    @Test func atTheOwnersTimeOfDay() throws {
        let item = try #require(calculator.dueItems(vehicleID: UUID(), records: [policy], readings: [], now: now).first)
        let reminders = item.reminders(now: now, hour: 19, minute: 30, calendar: Fixture.calendar)
        #expect(reminders.allSatisfy {
            Fixture.calendar.dateComponents([.hour, .minute], from: $0.date) == DateComponents(hour: 19, minute: 30)
        })
    }

    @Test func overdueItemsAreNotReminded() {
        let inspection = RecordSnapshot(kind: .inspection, date: Fixture.date("2024-09-11"), nextDueDate: Fixture.date("2026-09-11"))
        #expect(reminders([inspection]).isEmpty)
    }

    @Test func distanceItemsFollowTheirEstimatedDate() throws {
        let readings = [
            OdometerSnapshot(date: Fixture.date("2026-06-18"), value: 42_000),
            OdometerSnapshot(date: Fixture.date("2026-09-16"), value: 48_250),
        ]
        let oilChange = RecordSnapshot(kind: .maintenance, date: Fixture.date("2025-12-20"), mileage: 35_250,
                                       maintenanceItems: [.engineOil])
        // 1,861 km left at about 69 km a day: around 15 October, well before the date limit in December.
        let reminders = reminders([oilChange], readings: readings)
        #expect(reminders.map(\.daysBefore) == [7, 1])
        #expect(reminders.map { Fixture.day($0.date) } == ["2026-10-08", "2026-10-14"])
        #expect(reminders.allSatisfy { $0.isEstimate })
    }

    @Test func distanceItemsWithoutAnEstimateAreNotReminded() {
        let pads = RecordSnapshot(kind: .maintenance, date: Fixture.date("2025-12-20"), mileage: 35_250,
                                  maintenanceItems: [.brakePads])
        #expect(reminders([pads]).isEmpty)
    }
}
