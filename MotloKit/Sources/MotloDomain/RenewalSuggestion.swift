//
//  RenewalSuggestion.swift
//  MotloDomain
//
//  What a new period of an obligation starts as. An inspection is good for a
//  year in one country and two in another, and tax is paid once or twice a year,
//  so motlo repeats the owner's last period instead of keeping a table of
//  countries. The first time, it is a year; the owner corrects it.
//

import Foundation

public enum RenewalPeriod: Hashable, Sendable {
    case months(Int)
    case days(Int)

    public func end(from start: Date, calendar: Calendar) -> Date {
        switch self {
        case let .months(count): calendar.date(byAdding: .month, value: count, to: start) ?? start
        case let .days(count): calendar.date(byAdding: .day, value: count, to: start) ?? start
        }
    }

    /// The length of a period, in whole calendar months when it is that — a year
    /// from 29 February ends on 28 February — and in days otherwise. nil when it
    /// does not run forwards.
    public static func between(_ start: Date, _ end: Date, calendar: Calendar) -> RenewalPeriod? {
        let first = calendar.startOfDay(for: start)
        let last = calendar.startOfDay(for: end)
        guard last > first else { return nil }
        let months = calendar.dateComponents([.month], from: first, to: last).month ?? 0
        for candidate in [months, months + 1] where candidate > 0 {
            if let date = calendar.date(byAdding: .month, value: candidate, to: first),
               calendar.isDate(date, inSameDayAs: last) {
                return .months(candidate)
            }
        }
        return .days(calendar.dateComponents([.day], from: first, to: last).day ?? 0)
    }
}

public struct RenewalDraft: Hashable, Sendable {
    public let start: Date
    public let end: Date
    /// The insurer or station of the period before, if there was one.
    public let providerName: String?
    public let period: RenewalPeriod
    /// Whether the period repeats the one before rather than the one-year default.
    public let isRepeatedPeriod: Bool
}

public enum RenewalSuggestion {
    public static let defaultPeriod = RenewalPeriod.months(12)

    /// The length of the current period; nil before the first renewal.
    public static func period(for obligation: ObligationSnapshot, calendar: Calendar = .current) -> RenewalPeriod? {
        guard let current = obligation.currentRenewal else { return nil }
        return RenewalPeriod.between(current.date, current.validUntil, calendar: calendar)
    }

    /// A policy starts where the old one ends; anything else starts today. The
    /// amount is left for the owner. Days are at noon, as they are stored.
    public static func draft(for obligation: ObligationSnapshot, now: Date,
                             calendar: Calendar = .current) -> RenewalDraft {
        let repeated = period(for: obligation, calendar: calendar)
        let period = repeated ?? defaultPeriod
        let today = calendar.noon(of: now)
        let start = obligation.category.renewsFromPreviousEnd
            ? obligation.dueDate.map { calendar.noon(of: $0) } ?? today
            : today
        return RenewalDraft(start: start, end: period.end(from: start, calendar: calendar),
                            providerName: obligation.currentRenewal?.providerName,
                            period: period, isRepeatedPeriod: repeated != nil)
    }

    /// The end for a start the owner changed, the same period later.
    public static func end(from start: Date, for obligation: ObligationSnapshot,
                           calendar: Calendar = .current) -> Date {
        (period(for: obligation, calendar: calendar) ?? defaultPeriod)
            .end(from: calendar.noon(of: start), calendar: calendar)
    }
}
