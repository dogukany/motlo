//
//  VehicleRecord.swift
//  motlo
//
//  Something that happened to a vehicle: fuel bought, a service or a repair
//  done, an inspection passed, a premium or a tax paid, a reading taken. When,
//  at what reading, and what it cost, if the owner knows: a cost is optional,
//  so a service from before the app can be written down without inventing
//  one. It may have completed a reminder, belong to a document (the inspection
//  it passed, the policy it paid for) or have happened on a trip; deleting any
//  of those leaves the record in place. Its receipts go with it.
//

import Foundation
import SwiftData

@Model
final class VehicleRecord {
    var id: UUID = UUID()
    var kindRaw: String = "other"
    /// The day it happened, at its noon (`Calendar.noon(of:)`), so it stays
    /// that day in any time zone the phone is in later.
    var date: Date = Date.now
    /// Above zero when set, in the vehicle's `distanceUnit`.
    var odometer: Int?
    /// What it cost, in ten-thousandths of `currencyCode` (`Amount`); nil when
    /// the cost isn't known. Above zero when set.
    var amount: Int?
    /// Set exactly when there is an amount: the vehicle's currency at the time, kept.
    var currencyCode: String?
    var notes: String?
    var createdAt: Date = Date.now

    // The inverses are declared on the other side of each relationship.
    @Relationship(deleteRule: .nullify)
    var vehicle: Vehicle?
    /// The document it belongs to: the inspection it passed, the policy it paid for.
    @Relationship(deleteRule: .nullify)
    var document: Document?
    /// The reminder it completed.
    @Relationship(deleteRule: .nullify)
    var reminder: Reminder?
    /// The trip it happened on.
    @Relationship(deleteRule: .nullify)
    var trip: Trip?
    @Relationship(deleteRule: .cascade, inverse: \Attachment.record)
    var attachments: [Attachment]? = []

    init(vehicle: Vehicle, kind: RecordKind, date: Date = .now) {
        self.id = UUID()
        self.vehicle = vehicle
        self.kindRaw = kind.rawValue
        self.date = Calendar.current.noon(of: date)
        self.createdAt = .now
    }
}

extension VehicleRecord {
    var kind: RecordKind {
        get { RecordKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }

    /// Sets what it cost, or clears it. A new cost is in the vehicle's
    /// currency; one already written down keeps its own.
    func setAmount(_ stored: Int?) {
        guard let stored, stored > 0 else {
            amount = nil
            currencyCode = nil
            return
        }
        amount = stored
        if currencyCode == nil { currencyCode = vehicle?.defaultCurrencyCode }
    }

    /// The currency an amount for it is typed in: its own, otherwise its vehicle's.
    var entryCurrencyCode: String { currencyCode ?? vehicle?.defaultCurrencyCode ?? "" }
}

/// What a record is. The concepts are English; local names such as "Kasko"
/// or "MTV" are translations in the app's String Catalog.
nonisolated enum RecordKind: String, CaseIterable, Sendable {
    case fuel, maintenance, repair, inspection, insurance, tax, parking, toll, odometer, other

    /// What can be written down as something paid: everything but a bare reading.
    static let costKinds = allCases.filter { $0 != .odometer }
}
