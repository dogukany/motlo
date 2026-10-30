import Foundation

/// A day with no time, such as a record's or a policy's end, kept the same on
/// every device. Stored at noon where it was written, a synced phone more than
/// twelve hours west would read the day before; so it is stored as noon UTC of
/// its year, month and day, and read back as noon of that day here. The models
/// convert in their own accessors; nothing else does.
nonisolated enum StoredDay {
    static func store(_ date: Date, in timeZone: TimeZone = .current) -> Date {
        let day = gregorian(timeZone).dateComponents([.year, .month, .day], from: date)
        return noon(of: day, in: utc) ?? date
    }

    static func read(_ stored: Date, in timeZone: TimeZone = .current) -> Date {
        let day = utcCalendar.dateComponents([.year, .month, .day], from: stored)
        return noon(of: day, in: timeZone) ?? stored
    }

    private static let utc = TimeZone(identifier: "UTC") ?? .gmt
    private static let utcCalendar = gregorian(utc)

    /// Whatever calendar the phone shows, the stored day must not depend on it.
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
    /// A month's last day stays the last day: 31 December is followed by 30
    /// June, and that by 31 December, not 30.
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

/// How close a date is, and when the owner hears about it. Pure, so the
/// Garage, the details and the notifications never disagree.
nonisolated enum Due {
    /// Matches the first notification.
    static let soonWithin = 30
    static let reminderDays = [30, 7, 1, 0]
    static let reminderHour = 9
    /// iOS keeps 64 pending notifications per app; only the nearest are scheduled.
    static let reminderLimit = 64

    enum Status: Int, Comparable, Sendable {
        case overdue, soon, upcoming

        static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    /// Negative once it has passed.
    static func daysLeft(until end: Date, now: Date, calendar: Calendar = .current) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: end)).day ?? 0
    }

    static func status(daysLeft: Int) -> Status {
        if daysLeft < 0 { return .overdue }
        return daysLeft <= soonWithin ? .soon : .upcoming
    }

    /// At least one.
    static func monthsLeft(until end: Date, now: Date, calendar: Calendar = .current) -> Int {
        max(1, calendar.dateComponents([.month], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: end)).month ?? 1)
    }

    struct Item: Hashable, Sendable {
        let id: UUID
        let vehicleID: UUID
        let end: Date
    }

    /// One notification: everything on one car ending the same day, for one of the reminder days.
    struct Notice: Hashable, Sendable {
        let vehicleID: UUID
        let itemIDs: [UUID]
        let daysBefore: Int
        let date: Date

        var identifier: String { "\(vehicleID.uuidString)-\(daysBefore)-\(Int(date.timeIntervalSinceReferenceDate))" }
    }

    /// Nearest first, at most `limit`; moments already passed are skipped.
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
