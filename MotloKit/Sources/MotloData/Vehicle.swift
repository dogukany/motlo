//
//  Vehicle.swift
//  MotloData
//
//  The car itself, and what can be read off it: what to call it, what it has
//  cost, where its odometer stands and what is coming up.
//

import Foundation
import MotloDomain
import SwiftData

@Model
public final class Vehicle {
    /// Stable across devices; notifications and the selected-vehicle setting refer to it.
    public var id: UUID = UUID()
    public var plate: String = ""
    public var nickname: String?
    public var make: String = ""
    public var model: String?
    public var modelYear: Int?
    public var fuelRaw: String?
    /// Every amount on this vehicle's records is in this currency.
    public var currencyCode: String = "TRY"
    public var createdAt: Date = Date.now

    @Relationship(deleteRule: .cascade, inverse: \VehicleRecord.vehicle)
    public var records: [VehicleRecord]? = []
    @Relationship(deleteRule: .cascade, inverse: \VehicleReminder.vehicle)
    public var reminders: [VehicleReminder]? = []
    @Relationship(deleteRule: .cascade, inverse: \OdometerReading.vehicle)
    public var odometerReadings: [OdometerReading]? = []
    @Relationship(deleteRule: .cascade, inverse: \VehicleDocument.vehicle)
    public var documents: [VehicleDocument]? = []

    public init(plate: String = "", make: String = "", currencyCode: String = "TRY") {
        self.id = UUID()
        self.plate = plate
        self.make = make
        self.currencyCode = currencyCode
        self.createdAt = .now
    }
}

extension Vehicle {
    public var fuel: FuelType? {
        get { fuelRaw.flatMap(FuelType.init) }
        set { fuelRaw = newValue?.rawValue }
    }

    /// The nickname if there is one, otherwise the make and model.
    public var displayName: String {
        if let nickname, !nickname.isEmpty { return nickname }
        let name = [make, model].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
        return name.isEmpty ? plate : name
    }

    /// Make, model and year, without repeating whatever the name already says.
    public var subtitle: String {
        let makeAndModel = [make, model].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
        let parts = [
            (nickname?.isEmpty == false) ? makeAndModel : nil,
            modelYear.map(String.init),
        ]
        return parts.compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// Newest first.
    public var sortedRecords: [VehicleRecord] {
        (records ?? []).sorted { ($0.date, $0.id.uuidString) > ($1.date, $1.id.uuidString) }
    }

    public var openReminders: [VehicleReminder] {
        (reminders ?? []).filter { $0.completedAt == nil }
    }

    public var odometerHistory: OdometerHistory {
        OdometerHistory((odometerReadings ?? []).map { OdometerSnapshot(date: $0.date, value: $0.value) })
    }

    /// The most recent mileage the owner entered. Reminders are measured against
    /// this, never against an estimate.
    public var latestMileage: Int? { odometerHistory.latest?.value }

    /// Open reminders with how due each one is, most urgent first.
    public func upcoming(now: Date = .now, calculator: DueCalculator = DueCalculator()) -> [Upcoming] {
        let open = openReminders
        let evaluations = calculator.evaluate(open.map(\.snapshot), mileage: latestMileage, now: now)
        var upcoming: [Upcoming] = []
        for evaluation in evaluations {
            guard let reminder = open.first(where: { $0.id == evaluation.id }) else { continue }
            upcoming.append(Upcoming(reminder: reminder, due: evaluation))
        }
        return upcoming
    }

    /// Total spent in the vehicle's currency between two dates, in minor units.
    public func spending(from start: Date, to end: Date = .distantFuture) -> Int {
        (records ?? []).reduce(0) { total, record in
            guard record.date >= start, record.date < end,
                  record.currencyCode == currencyCode, let amount = record.amountMinor
            else { return total }
            return total + amount
        }
    }
}

/// A reminder and how close it is, which is how every screen shows one.
nonisolated public struct Upcoming: Identifiable {
    public let reminder: VehicleReminder
    public let due: DueEvaluation

    public init(reminder: VehicleReminder, due: DueEvaluation) {
        self.reminder = reminder
        self.due = due
    }

    public var id: UUID { due.id }
}
