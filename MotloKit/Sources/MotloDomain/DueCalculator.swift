//
//  DueCalculator.swift
//  MotloDomain
//
//  Derives a vehicle's upcoming obligations and maintenance from its records.
//  Pure: same input, same output. Screens, widgets and notification scheduling
//  all read from here.
//

import Foundation

public enum DueStatus: Int, Comparable, Sendable {
    case overdue, soon, ok

    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

public enum DueSubject: Hashable, Sendable {
    case obligation(RecordKind, InsuranceCoverage?)
    case maintenance(MaintenanceItem)
}

public enum DueTrigger: Sendable {
    case date, distance
}

public struct DueItem: Identifiable, Sendable {
    public var id: String { "\(vehicleID)-\(subject)" }
    public let vehicleID: UUID
    public let subject: DueSubject
    /// When the current period began: the policy's start, the last inspection or payment, the last service.
    public let since: Date?
    public let dueDate: Date?
    public let dueDistance: Int?
    /// When `dueDistance` is expected to be reached, if there is a daily average.
    public let estimatedDistanceDate: Date?
    /// Whichever limit comes first.
    public let trigger: DueTrigger
    public let status: DueStatus
    /// Negative when past due.
    public let daysLeft: Int?
    public let distanceLeft: Int?

    /// The earlier of the due date and the estimated distance date.
    public var effectiveDate: Date? {
        [dueDate, estimatedDistanceDate].compactMap { $0 }.min()
    }

    /// How much of the period has passed, 0...1; 1 once it is due.
    public func elapsed(now: Date) -> Double? {
        guard let since, let end = effectiveDate, end > since else { return nil }
        return min(max(now.timeIntervalSince(since) / end.timeIntervalSince(since), 0), 1)
    }
}

public struct DueCalculator: Sendable {
    public var distanceUnit: DistanceUnit
    public var calendar: Calendar
    /// Within this many days or distance units an item becomes `soon`.
    public var soonDays = 30
    public var soonDistance = 1_000

    public init(distanceUnit: DistanceUnit, calendar: Calendar = .current) {
        self.distanceUnit = distanceUnit
        self.calendar = calendar
    }

    /// Daily average over the last 365 days; needs two readings at least seven days apart.
    public func dailyDistance(_ readings: [OdometerSnapshot], now: Date) -> Double? {
        let windowStart = calendar.date(byAdding: .day, value: -365, to: now) ?? now
        let recent = readings.filter { $0.date >= windowStart }.sorted { $0.date < $1.date }
        guard let first = recent.first, let last = recent.last else { return nil }
        let days = last.date.timeIntervalSince(first.date) / 86_400
        guard days >= 7, last.value > first.value else { return nil }
        return Double(last.value - first.value) / days
    }

    /// Today's estimated odometer; the last reading when there is no average.
    public func currentDistance(_ readings: [OdometerSnapshot], now: Date) -> Int? {
        guard let last = readings.max(by: { $0.date < $1.date }) else { return nil }
        guard let perDay = dailyDistance(readings, now: now) else { return last.value }
        let days = max(0, now.timeIntervalSince(last.date) / 86_400)
        return last.value + Int((perDay * days).rounded())
    }

    public func dueItems(vehicleID: UUID, records: [RecordSnapshot], readings: [OdometerSnapshot],
                         now: Date = .now) -> [DueItem] {
        let context = Context(calculator: self, vehicleID: vehicleID, now: now,
                              perDay: dailyDistance(readings, now: now),
                              odometer: currentDistance(readings, now: now))
        let items = obligationItems(records, context) + maintenanceItems(records, context)
        return items.sorted { lhs, rhs in
            if lhs.status != rhs.status { return lhs.status < rhs.status }
            return (lhs.effectiveDate ?? .distantFuture) < (rhs.effectiveDate ?? .distantFuture)
        }
    }

    // MARK: - Obligations

    /// Inspection, each insurance coverage and tax are due on the furthest date their
    /// records cover. A late payment or an old policy entered afterwards never moves it back.
    private func obligationItems(_ records: [RecordSnapshot], _ context: Context) -> [DueItem] {
        let obligations = records.filter { [.inspection, .insurance, .tax].contains($0.kind) }
        let bySubject = Dictionary(grouping: obligations) { record in
            DueSubject.obligation(record.kind, record.kind == .insurance ? record.coverage ?? .other : nil)
        }
        return bySubject.compactMap { subject, list in
            let current = list.filter { $0.nextDueDate != nil }.max { $0.nextDueDate! < $1.nextDueDate! }
            return context.item(subject, since: current?.date, date: current?.nextDueDate)
        }
    }

    // MARK: - Maintenance

    /// Each catalogue item that has been done at least once, next due after its common interval.
    private func maintenanceItems(_ records: [RecordSnapshot], _ context: Context) -> [DueItem] {
        MaintenanceItem.allCases.compactMap { item in
            guard let last = records.filter({ $0.maintenanceItems.contains(item) }).latest else { return nil }
            let interval = item.defaultInterval(in: distanceUnit)
            let date = interval.months.flatMap { calendar.date(byAdding: .month, value: $0, to: last.date) }
            let distance = interval.distance.flatMap { step in last.mileage.map { $0 + step } }
            return context.item(.maintenance(item), since: last.date, date: date, distance: distance)
        }
    }

    // MARK: - Status

    private struct Context {
        let calculator: DueCalculator
        let vehicleID: UUID
        let now: Date
        let perDay: Double?
        let odometer: Int?

        func item(_ subject: DueSubject, since: Date?, date: Date?, distance: Int? = nil) -> DueItem? {
            guard date != nil || distance != nil else { return nil }
            let calendar = calculator.calendar
            let today = calendar.startOfDay(for: now)
            let daysLeft = date.map { calendar.dateComponents([.day], from: today, to: calendar.startOfDay(for: $0)).day ?? 0 }
            let distanceLeft = distance.flatMap { limit in odometer.map { limit - $0 } }

            var distanceDate: Date?
            if let distanceLeft, let perDay, perDay > 0 {
                distanceDate = calendar.date(byAdding: .day, value: Int((Double(distanceLeft) / perDay).rounded()), to: now)
            }
            let daysToDistance = distanceDate.map { calendar.dateComponents([.day], from: today, to: $0).day ?? 0 }

            let trigger: DueTrigger
            if let date, let distanceDate {
                trigger = distanceDate < date ? .distance : .date
            } else if date == nil || (distanceLeft ?? 1) <= 0 {
                trigger = .distance
            } else {
                trigger = .date
            }

            let overdue = (daysLeft ?? 1) < 0 || (distanceLeft ?? 1) < 0
            let soon = (daysLeft ?? .max) <= calculator.soonDays
                || (distanceLeft ?? .max) <= calculator.soonDistance
                || (daysToDistance ?? .max) <= calculator.soonDays

            return DueItem(vehicleID: vehicleID, subject: subject, since: since, dueDate: date, dueDistance: distance,
                           estimatedDistanceDate: distanceDate, trigger: trigger,
                           status: overdue ? .overdue : (soon ? .soon : .ok),
                           daysLeft: daysLeft, distanceLeft: distanceLeft)
        }
    }
}

private extension Array where Element == RecordSnapshot {
    var latest: RecordSnapshot? { self.max { $0.date < $1.date } }
}
