import Foundation

nonisolated enum StoredDay {
    /// The day `date` falls on here, as it is stored.
    static func store(_ date: Date, in timeZone: TimeZone = .current) -> Date {
        let day = gregorian(timeZone).dateComponents([.year, .month, .day], from: date)
        return noon(of: day, in: utc) ?? date
    }

    /// A stored day as noon of that same day here.
    static func read(_ stored: Date, in timeZone: TimeZone = .current) -> Date {
        let day = gregorian(utc).dateComponents([.year, .month, .day], from: stored)
        return noon(of: day, in: timeZone) ?? stored
    }

    private static let utc = TimeZone(identifier: "UTC") ?? .gmt

    /// Gregorian whatever calendar the phone shows: the stored day must not
    /// depend on it.
    private static func gregorian(_ timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    private static func noon(of day: DateComponents, in timeZone: TimeZone) -> Date? {
        var components = day
        components.hour = 12
        return gregorian(timeZone).date(from: components)
    }
}

nonisolated extension Calendar {
    /// `months` after `date`, a month's last day staying the last day: 31
    /// December is followed by 30 June, and that by 31 December, not 30.
    func date(byAddingMonths months: Int, keepingMonthEnd date: Date) -> Date {
        guard let moved = self.date(byAdding: .month, value: months, to: date) else { return date }
        guard let days = range(of: .day, in: .month, for: date),
              component(.day, from: date) == days.upperBound - 1,
              let end = range(of: .day, in: .month, for: moved)?.upperBound
        else { return moved }
        var components = dateComponents([.year, .month, .hour, .minute, .second], from: moved)
        components.day = end - 1
        return self.date(from: components) ?? moved
    }
}

nonisolated enum Due {
    /// Within this many days a date is close. Matches the first reminder.
    static let soonWithin = 30
    /// The reminders, in days before the end date; 0 is the day itself.
    static let reminderDays = [30, 7, 1, 0]
    /// The hour they arrive at.
    static let reminderHour = 9
    /// iOS keeps 64 pending notifications per app; only the nearest are scheduled.
    static let reminderLimit = 64

    enum Status: Int, Comparable, Sendable {
        case overdue, soon, upcoming

        static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    /// Whole days from today to the end date; negative once it has passed.
    static func daysLeft(until end: Date, now: Date, calendar: Calendar = .current) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: end)).day ?? 0
    }

    static func status(daysLeft: Int) -> Status {
        if daysLeft < 0 { return .overdue }
        return daysLeft <= soonWithin ? .soon : .upcoming
    }

    /// Whole months from today to the end date, at least one.
    static func monthsLeft(until end: Date, now: Date, calendar: Calendar = .current) -> Int {
        max(1, calendar.dateComponents([.month], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: end)).month ?? 1)
    }

    /// One end date to remind about.
    struct Item: Hashable, Sendable {
        let id: UUID
        let vehicleID: UUID
        let end: Date
    }

    /// One notification: everything on the same car that ends on the same day,
    /// for one of the reminder days. Not a `Reminder`, the thing to be done.
    struct Notice: Hashable, Sendable {
        let vehicleID: UUID
        let itemIDs: [UUID]
        let daysBefore: Int
        let date: Date

        var identifier: String { "\(vehicleID.uuidString)-\(daysBefore)-\(Int(date.timeIntervalSinceReferenceDate))" }
    }

    /// Every reminder still ahead, nearest first, at most `limit`. Moments that
    /// have passed are skipped, so a date tomorrow only gets its remaining ones.
    static func notices(for items: [Item], now: Date, calendar: Calendar = .current,
                        limit: Int = reminderLimit) -> [Notice] {
        var groups: [Key: [UUID]] = [:]
        for item in items {
            for days in reminderDays {
                guard let day = calendar.date(byAdding: .day, value: -days, to: calendar.startOfDay(for: item.end)),
                      let fire = calendar.date(bySettingHour: reminderHour, minute: 0, second: 0, of: day),
                      fire > now
                else { continue }
                groups[Key(vehicleID: item.vehicleID, daysBefore: days, date: fire), default: []].append(item.id)
            }
        }
        return groups
            .map { Notice(vehicleID: $0.key.vehicleID, itemIDs: $0.value, daysBefore: $0.key.daysBefore, date: $0.key.date) }
            .sorted { ($0.date, $0.identifier) < ($1.date, $1.identifier) }
            .prefix(limit)
            .map { $0 }
    }

    private struct Key: Hashable {
        let vehicleID: UUID
        let daysBefore: Int
        let date: Date
    }
}
