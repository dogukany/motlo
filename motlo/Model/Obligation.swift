//
//  Obligation.swift
//  motlo
//
//  Something the car is kept up to date on and runs out on a date: a policy,
//  its inspection, its tax, or anything else the owner names. motlo reminds the
//  owner before the end date. Renewing moves the period on; the obligation
//  itself stays the car's.
//

import Foundation
import SwiftData

@Model
final class Obligation {
    var id: UUID = UUID()
    var kindRaw: String = "other"
    /// The owner's name for it; the only name an `.other` has.
    var customName: String?
    /// Who it is with: the insurer, the inspection station.
    var provider: String?
    /// The policy or document number.
    var reference: String?
    /// Both days are stored at their noon (`Calendar.noon(of:)`).
    var startDate: Date?
    var endDate: Date?
    var notes: String?
    var createdAt: Date = Date.now

    var vehicle: Vehicle?

    init(kind: ObligationKind = .other, vehicle: Vehicle? = nil) {
        self.id = UUID()
        self.kindRaw = kind.rawValue
        self.vehicle = vehicle
        self.createdAt = .now
    }
}

extension Obligation {
    var kind: ObligationKind {
        get { ObligationKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }
}

/// What an obligation is. The concepts are English and belong to no country;
/// "Kasko" and "MTV" are their Turkish names in the String Catalog.
nonisolated enum ObligationKind: String, CaseIterable, Sendable {
    case liabilityInsurance, comprehensiveInsurance, inspection, vehicleTax, other

    /// A policy is with an insurer and has a number; a tax has neither.
    var hasProvider: Bool { self != .vehicleTax }
    var hasReference: Bool { self == .liabilityInsurance || self == .comprehensiveInsurance }
}

nonisolated extension Calendar {
    /// A day as motlo stores it: its noon. Midnight would read as the day before
    /// once the phone is in a time zone further west; noon stays the same day.
    func noon(of date: Date) -> Date {
        self.date(bySettingHour: 12, minute: 0, second: 0, of: startOfDay(for: date)) ?? date
    }
}
