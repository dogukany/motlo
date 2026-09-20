//
//  VehicleReminder.swift
//  MotloData
//
//  Something still to come, by date, by mileage or both — and the rules for
//  meeting one: it either rolls forward or it is done.
//

import Foundation
import MotloDomain
import SwiftData

@Model
public final class VehicleReminder {
    public var id: UUID = UUID()
    public var kindRaw: String = "other"
    /// Insurance only.
    public var coverageRaw: String?
    /// Only `.other` reminders are named by the owner; the rest read as their kind.
    public var customTitle: String?
    /// At least one of `dueDate` and `targetMileage` is set.
    public var dueDate: Date?
    public var targetMileage: Int?
    /// How it comes back once met: months from the date it was met, or a distance
    /// added to the mileage it was met at.
    public var repeatMonths: Int?
    public var repeatDistance: Int?
    public var notes: String?
    public var createdAt: Date = Date.now
    /// Set once it is met and does not repeat; done reminders are out of the way
    /// and never notify.
    public var completedAt: Date?

    public var vehicle: Vehicle?

    public init(kindRaw: String, vehicle: Vehicle? = nil) {
        self.id = UUID()
        self.kindRaw = kindRaw
        self.vehicle = vehicle
        self.createdAt = .now
    }
}

extension VehicleReminder {
    public var kind: ReminderKind {
        get { ReminderKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }

    public var coverage: InsuranceCoverage? {
        get { coverageRaw.flatMap(InsuranceCoverage.init) }
        set { coverageRaw = newValue?.rawValue }
    }

    public var isDone: Bool { completedAt != nil }

    public var snapshot: ReminderSnapshot {
        ReminderSnapshot(id: id, vehicleID: vehicle?.id ?? id, kind: kind, coverage: coverage,
                         title: customTitle, dueDate: dueDate, targetMileage: targetMileage,
                         isDone: completedAt != nil)
    }

    /// Whether this reminder is the one an obligation record renews.
    public func matches(kind: RecordKind, coverage: InsuranceCoverage?) -> Bool {
        self.kind.recordKind == kind && (kind != .insurance || self.coverage == coverage)
    }

    /// Meeting a reminder: it moves to its next date or target when it repeats, and
    /// is marked done when it doesn't. `date` and `mileage` are what it was met at.
    public func complete(on date: Date = .now, mileage: Int? = nil, calendar: Calendar = .current) {
        var rolled = false
        if let months = repeatMonths, dueDate != nil {
            dueDate = calendar.date(byAdding: .month, value: months, to: date)
            rolled = dueDate != nil
        }
        if let distance = repeatDistance, targetMileage != nil, let mileage {
            targetMileage = mileage + distance
            rolled = true
        }
        completedAt = rolled ? nil : date
    }

    /// Moves a renewed obligation to the new end date, keeping the reminder that is
    /// already there instead of piling up a second one.
    public func renew(until newDueDate: Date) {
        if let current = dueDate, current >= newDueDate, completedAt == nil { return }
        dueDate = newDueDate
        completedAt = nil
    }
}
