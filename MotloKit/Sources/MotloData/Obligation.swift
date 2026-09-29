//
//  Obligation.swift
//  MotloData
//
//  Something the vehicle is kept up to date on — its inspection, a policy, its
//  tax, a vignette — and the renewals that carried it from period to period.
//  An obligation is never deleted on its own: letting it go stops tracking it
//  and keeps its history.
//

import Foundation
import MotloDomain
import SwiftData

@Model
public final class Obligation {
    public var id: UUID = UUID()
    public var categoryRaw: String = "other"
    /// Set for the ready-made items, whose names come from the translation.
    public var templateRaw: String?
    /// The owner's own name. Items without a template always have one.
    public var customName: String?
    /// The end date given when tracking started; used until the first renewal.
    public var setupDueDate: Date?
    public var isTracked: Bool = true
    public var createdAt: Date = Date.now

    public var vehicle: Vehicle?
    @Relationship(deleteRule: .nullify, inverse: \VehicleRecord.obligation)
    public var records: [VehicleRecord]? = []

    public init(category: ObligationCategory, template: ObligationTemplate? = nil, vehicle: Vehicle? = nil) {
        self.id = UUID()
        self.categoryRaw = category.rawValue
        self.templateRaw = template?.rawValue
        self.vehicle = vehicle
        self.createdAt = .now
    }
}

extension Obligation {
    public var category: ObligationCategory {
        get { ObligationCategory(rawValue: categoryRaw) ?? .other }
        set { categoryRaw = newValue.rawValue }
    }

    public var template: ObligationTemplate? { templateRaw.flatMap(ObligationTemplate.init) }

    public var nameSource: ObligationName {
        if let customName, !customName.isEmpty { return .custom(customName) }
        if let template { return .template(template) }
        return .category(category)
    }

    /// A blank name goes back to the template's.
    public func rename(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        customName = trimmed.isEmpty ? nil : trimmed
    }

    /// Its periods, newest first.
    public var renewals: [VehicleRecord] {
        (records ?? [])
            .filter { $0.kind == .renewal && $0.validUntil != nil }
            .sorted { ($0.date, $0.id.uuidString) > ($1.date, $1.id.uuidString) }
    }

    public var snapshot: ObligationSnapshot {
        ObligationSnapshot(
            id: id, vehicleID: vehicle?.id ?? id, category: category, isTracked: isTracked,
            createdAt: createdAt, setupDueDate: setupDueDate,
            renewals: renewals.compactMap { record in
                record.validUntil.map { RenewalSnapshot(date: record.date, validUntil: $0, providerName: record.providerName) }
            })
    }

    /// The date given before any renewal, stored as its day's noon.
    public func setDueDate(_ date: Date?, calendar: Calendar = .current) {
        setupDueDate = date.map { calendar.noon(of: $0) }
    }

    /// A renewal that reaches the setup date has taken over from it.
    func retireSetupDate(reachedBy end: Date) {
        if let setupDueDate, end >= setupDueDate { self.setupDueDate = nil }
    }

    /// When it runs out; nil while it waits for a date.
    public var dueDate: Date? { snapshot.dueDate }

    /// Logs one period. The record takes the vehicle's currency like any other.
    @discardableResult
    public func renew(from start: Date, until end: Date, in context: ModelContext,
                      calendar: Calendar = .current) -> VehicleRecord {
        let record = VehicleRecord(kindRaw: RecordKind.renewal.rawValue, date: start, vehicle: vehicle)
        context.insert(record)
        record.obligation = self
        record.setPeriod(from: start, until: end, calendar: calendar)
        return record
    }
}
