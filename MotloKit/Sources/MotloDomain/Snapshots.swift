//
//  Snapshots.swift
//  MotloDomain
//
//  Plain values the calculations read. They mirror the stored models without
//  depending on them, so every rule here is testable without a database.
//

import Foundation

public struct ReminderSnapshot: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let vehicleID: UUID
    public let kind: ReminderKind
    public let coverage: InsuranceCoverage?
    /// Set only for `.other`, where the owner names it themselves.
    public let title: String?
    public let dueDate: Date?
    public let targetMileage: Int?
    public let isDone: Bool

    public init(id: UUID, vehicleID: UUID, kind: ReminderKind, coverage: InsuranceCoverage? = nil,
                title: String? = nil, dueDate: Date? = nil, targetMileage: Int? = nil, isDone: Bool = false) {
        self.id = id
        self.vehicleID = vehicleID
        self.kind = kind
        self.coverage = coverage
        self.title = title
        self.dueDate = dueDate
        self.targetMileage = targetMileage
        self.isDone = isDone
    }

    /// A reminder with neither a date nor a target says nothing; the forms don't allow it.
    public var isTrackable: Bool { !isDone && (dueDate != nil || targetMileage != nil) }
}

public struct OdometerSnapshot: Hashable, Sendable {
    public let date: Date
    public let value: Int

    public init(date: Date, value: Int) {
        self.date = date
        self.value = value
    }
}
