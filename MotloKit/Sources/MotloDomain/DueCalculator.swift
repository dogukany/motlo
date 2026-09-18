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

public struct DueItem: Identifiable, Hashable, Sendable {
    public var id: String { "\(vehicleID)-\(subject)" }
    public let vehicleID: UUID
    public let subject: DueSubject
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
    /// Proposed by the country rules, not yet confirmed by a record.
    public let isSuggestion: Bool

    /// The earlier of the due date and the estimated distance date.
    public var effectiveDate: Date? {
        [dueDate, estimatedDistanceDate].compactMap { $0 }.min()
    }
}

public struct DueCalculator: Sendable {
    public var rules: CountryRules
    public var calendar: Calendar
    /// Within this many days or distance units an item becomes `soon`.
    public var soonDays = 30
    public var soonDistance = 1_000

    public init(rules: CountryRules, calendar: Calendar = .current) {
        self.rules = rules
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

    public func dueItems(vehicle: VehicleSnapshot, records: [RecordSnapshot], readings: [OdometerSnapshot],
                         now: Date = .now) -> [DueItem] {
        let context = Context(calculator: self, vehicle: vehicle, now: now,
                              perDay: dailyDistance(readings, now: now),
                              odometer: currentDistance(readings, now: now))
        var items: [DueItem] = []
        items += insuranceItems(records, context)
        items += inspectionItems(records, vehicle, context)
        items += taxItems(records, vehicle, context)
        items += maintenanceItems(records, context)
        return items.sorted { lhs, rhs in
            if lhs.status != rhs.status { return lhs.status < rhs.status }
            return (lhs.effectiveDate ?? .distantFuture) < (rhs.effectiveDate ?? .distantFuture)
        }
    }

    // MARK: - Obligations

    /// The latest policy per coverage.
    private func insuranceItems(_ records: [RecordSnapshot], _ context: Context) -> [DueItem] {
        let byCoverage = Dictionary(grouping: records.filter { $0.kind == .insurance }) { $0.coverage ?? .other }
        return byCoverage.compactMap { coverage, list in
            guard let last = list.latest else { return nil }
            let due = last.nextDueDate ?? calendar.date(byAdding: .year, value: 1, to: last.date)
            return context.item(.obligation(.insurance, coverage), date: due)
        }
    }

    /// From the latest inspection, otherwise suggested from the first registration.
    private func inspectionItems(_ records: [RecordSnapshot], _ vehicle: VehicleSnapshot, _ context: Context) -> [DueItem] {
        if let last = records.filter({ $0.kind == .inspection }).latest {
            let validity = rules.inspection.flatMap { calendar.date(byAdding: .month, value: $0.everyMonths, to: last.date) }
            return [context.item(.obligation(.inspection, nil), date: last.nextDueDate ?? validity)].compactMap { $0 }
        }
        guard let registered = vehicle.firstRegistration,
              let due = rules.suggestedInspection(firstRegistration: registered, after: vehicle.trackingStart, calendar: calendar)
        else { return [] }
        return [context.item(.obligation(.inspection, nil), date: due, suggestion: true)].compactMap { $0 }
    }

    /// Due on the furthest date any payment covers, so a late payment never counts
    /// for the wrong installment. With no payment, the first installment since tracking started.
    private func taxItems(_ records: [RecordSnapshot], _ vehicle: VehicleSnapshot, _ context: Context) -> [DueItem] {
        if let covered = records.filter({ $0.kind == .tax }).compactMap(\.nextDueDate).max() {
            return [context.item(.obligation(.tax, nil), date: covered)].compactMap { $0 }
        }
        let horizon = calendar.date(byAdding: .year, value: 1, to: context.now) ?? context.now
        guard let first = rules.taxDeadlines(from: vehicle.trackingStart, to: horizon, calendar: calendar).first else { return [] }
        return [context.item(.obligation(.tax, nil), date: first, suggestion: true)].compactMap { $0 }
    }

    // MARK: - Maintenance

    /// Each catalogue item that has been done at least once, with its default interval.
    private func maintenanceItems(_ records: [RecordSnapshot], _ context: Context) -> [DueItem] {
        MaintenanceItem.allCases.compactMap { item in
            guard let last = records.filter({ $0.maintenanceItems.contains(item) }).latest else { return nil }
            let interval = item.defaultInterval(in: rules.distanceUnit)
            let date = last.nextDueDate ?? interval.months.flatMap { calendar.date(byAdding: .month, value: $0, to: last.date) }
            let distance = last.nextDueMileage ?? interval.distance.flatMap { step in last.mileage.map { $0 + step } }
            return context.item(.maintenance(item), date: date, distance: distance)
        }
    }

    // MARK: - Status

    private struct Context {
        let calculator: DueCalculator
        let vehicle: VehicleSnapshot
        let now: Date
        let perDay: Double?
        let odometer: Int?

        func item(_ subject: DueSubject, date: Date?, distance: Int? = nil, suggestion: Bool = false) -> DueItem? {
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

            return DueItem(vehicleID: vehicle.id, subject: subject, dueDate: date, dueDistance: distance,
                           estimatedDistanceDate: distanceDate, trigger: trigger,
                           status: overdue ? .overdue : (soon ? .soon : .ok),
                           daysLeft: daysLeft, distanceLeft: distanceLeft, isSuggestion: suggestion)
        }
    }
}

private extension Array where Element == RecordSnapshot {
    var latest: RecordSnapshot? { self.max { $0.date < $1.date } }
}
