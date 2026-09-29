//
//  Vehicle.swift
//  MotloData
//
//  The car itself, and what can be read off it: what to call it, where its
//  odometer stands and what is coming up.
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
    /// Every amount on this vehicle's records is in this currency. A car kept
    /// abroad keeps the currency it was bought in, so it belongs to the vehicle
    /// and not to the app.
    public var currencyCode: String = "USD"
    public var createdAt: Date = Date.now

    @Relationship(deleteRule: .cascade, inverse: \VehicleRecord.vehicle)
    public var records: [VehicleRecord]? = []
    @Relationship(deleteRule: .cascade, inverse: \Obligation.vehicle)
    public var obligations: [Obligation]? = []
    @Relationship(deleteRule: .cascade, inverse: \OdometerReading.vehicle)
    public var odometerReadings: [OdometerReading]? = []

    public init(plate: String = "", make: String = "",
                currencyCode: String = Vehicle.localCurrencyCode) {
        self.id = UUID()
        self.plate = plate
        self.make = make
        self.currencyCode = currencyCode
        self.createdAt = .now
    }
}

extension Vehicle {
    /// What a new vehicle starts in: whatever the owner's region spends.
    public static var localCurrencyCode: String {
        Locale.current.currency?.identifier ?? "USD"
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

    public var odometerHistory: OdometerHistory {
        OdometerHistory((odometerReadings ?? []).map { OdometerSnapshot(date: $0.date, value: $0.value) })
    }

    /// The most recent mileage the owner entered.
    public var latestMileage: Int? { odometerHistory.latest?.value }

    /// What the vehicle is kept up to date on, in the order it was added.
    public var trackedObligations: [Obligation] {
        (obligations ?? []).filter(\.isTracked).sorted { $0.createdAt < $1.createdAt }
    }

    /// The template's item, tracked or not. A template is never tracked twice.
    public func obligation(for template: ObligationTemplate) -> Obligation? {
        (obligations ?? []).first { $0.template == template }
    }

    /// Starts tracking a template, or takes up one that was let go, with its history.
    @discardableResult
    public func track(_ template: ObligationTemplate, until dueDate: Date? = nil,
                      in context: ModelContext, calendar: Calendar = .current) -> Obligation {
        if let existing = obligation(for: template) {
            existing.isTracked = true
            if existing.renewals.isEmpty, let dueDate { existing.setDueDate(dueDate, calendar: calendar) }
            return existing
        }
        let obligation = Obligation(category: template.category, template: template, vehicle: self)
        obligation.setDueDate(dueDate, calendar: calendar)
        context.insert(obligation)
        return obligation
    }

    /// Starts tracking something the owner names themselves.
    @discardableResult
    public func track(named name: String, category: ObligationCategory, until dueDate: Date?,
                      in context: ModelContext, calendar: Calendar = .current) -> Obligation {
        let obligation = Obligation(category: category, vehicle: self)
        obligation.rename(name)
        obligation.setDueDate(dueDate, calendar: calendar)
        context.insert(obligation)
        return obligation
    }

    /// Tracked obligations with a date, nearest first.
    public func dueItems(now: Date = .now, calendar: Calendar = .current) -> [DueItem] {
        DueCalculator.items(for: (obligations ?? []).map(\.snapshot), now: now, calendar: calendar)
    }

    public func dueSnapshot(now: Date = .now, calendar: Calendar = .current) -> VehicleDueSnapshot {
        VehicleDueSnapshot(vehicleID: id, items: dueItems(now: now, calendar: calendar))
    }
}
