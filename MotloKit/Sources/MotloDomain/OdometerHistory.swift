//
//  OdometerHistory.swift
//  MotloDomain
//
//  What a vehicle's mileage entries say: the latest one, how fast it climbs,
//  and where it probably stands today. motlo never reads a real odometer, so
//  everything here comes from what the owner entered.
//

import Foundation

public struct OdometerHistory: Sendable {
    /// Oldest first.
    public let readings: [OdometerSnapshot]
    public var calendar: Calendar

    public init(_ readings: [OdometerSnapshot], calendar: Calendar = .current) {
        self.readings = readings.sorted { $0.date < $1.date }
        self.calendar = calendar
    }

    /// The most recent entry. Reminders compare against this, never against an estimate.
    public var latest: OdometerSnapshot? { readings.last }

    public var isEmpty: Bool { readings.isEmpty }

    /// Distance a day over the last year; nil until two entries are a week apart.
    public func dailyDistance(now: Date) -> Double? {
        let windowStart = calendar.date(byAdding: .day, value: -365, to: now) ?? now
        let recent = readings.filter { $0.date >= windowStart }
        guard let first = recent.first, let last = recent.last else { return nil }
        let days = last.date.timeIntervalSince(first.date) / 86_400
        guard days >= 7, last.value > first.value else { return nil }
        return Double(last.value - first.value) / days
    }

    /// Where the odometer probably stands now: only used to prefill a form, never
    /// shown as if the owner had entered it.
    public func projected(now: Date) -> Int? {
        guard let latest else { return nil }
        guard let perDay = dailyDistance(now: now) else { return latest.value }
        let days = max(0, now.timeIntervalSince(latest.date) / 86_400)
        return latest.value + Int((perDay * days).rounded())
    }

    /// Roughly how many days until the odometer reaches `mileage`; nil without an
    /// average, or when it is already past.
    public func daysUntil(_ mileage: Int, now: Date) -> Int? {
        guard let perDay = dailyDistance(now: now), perDay > 0,
              let current = projected(now: now), mileage > current
        else { return nil }
        return Int((Double(mileage - current) / perDay).rounded())
    }
}
