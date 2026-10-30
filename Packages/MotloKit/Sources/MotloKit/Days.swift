import Foundation

/// A day with no time, such as a record's or a policy's end, kept the same on
/// every device. Stored at noon where it was written, a synced phone more than
/// twelve hours west would read the day before; so it is stored as noon UTC of
/// its year, month and day, and read back as noon of that day here. The models
/// convert in their own accessors; nothing else does.
public enum StoredDay {
    public static func store(_ date: Date, in timeZone: TimeZone = .current) -> Date {
        let day = gregorian(timeZone).dateComponents([.year, .month, .day], from: date)
        return noon(of: day, in: utc) ?? date
    }

    public static func read(_ stored: Date, in timeZone: TimeZone = .current) -> Date {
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

extension Calendar {
    /// A month's last day stays the last day: 31 December is followed by 30
    /// June, and that by 31 December, not 30.
    public func date(byAddingMonths months: Int, keepingMonthEnd date: Date) -> Date {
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

/// How close a date is. Pure, so the Garage, Coming Up and the details never disagree.
public enum Due {
    /// Matches the first notification.
    public static let soonWithin = 30

    public enum Status: Sendable {
        case overdue, soon, upcoming

        /// Late or close: set in a heavier weight, as it has no colour of its own.
        public var isPressing: Bool { self != .upcoming }
    }

    /// Negative once it has passed.
    public static func daysLeft(until end: Date, now: Date) -> Int {
        let calendar = Calendar.current
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: end)).day ?? 0
    }

    public static func status(until end: Date, now: Date = .now) -> Status {
        let days = daysLeft(until: end, now: now)
        if days < 0 { return .overdue }
        return days <= soonWithin ? .soon : .upcoming
    }

    /// At least one.
    public static func monthsLeft(until end: Date, now: Date) -> Int {
        let calendar = Calendar.current
        return max(1, calendar.dateComponents([.month], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: end)).month ?? 1)
    }
}
