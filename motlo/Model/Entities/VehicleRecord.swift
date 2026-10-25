//
//  VehicleRecord.swift
//  motlo
//
//  Something that happened to a vehicle: fuel bought, a service or a repair
//  done, an inspection passed, a premium or a tax paid, a reading taken. When,
//  at what reading, and what it cost, if the owner knows: a cost is optional,
//  so is how much fuel or charge was bought and whether the tank was filled,
//  so a service from before the app can be written down without inventing
//  one. It may have completed a reminder, belong to a document (the inspection
//  it passed, the policy it paid for); deleting either leaves the record in
//  place. Its receipts go with it.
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
    /// What it cost, in ten-thousandths of the currency chosen in Settings
    /// (`Amount`); nil when the cost isn't known. Above zero when set.
    var amount: Int?
    /// How much fuel or charge was bought, in thousandths of `quantityUnit`
    /// (`Quantity`); fuel records only. Above zero when set.
    var quantity: Int?
    /// A `QuantityUnit`, set with `quantity`: what it is counted in, as typed.
    var quantityUnitRaw: String?
    /// Filled to the brim (or fully charged): consumption is measured between two full ones.
    var isFullTank: Bool = true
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

    var quantityUnit: QuantityUnit? { quantityUnitRaw.flatMap(QuantityUnit.init) }
}

/// What a record is. The concepts are English; local names such as "Kasko"
/// or "MTV" are translations in the app's String Catalog.
nonisolated enum RecordKind: String, CaseIterable, Sendable {
    case fuel, maintenance, repair, inspection, insurance, tax, parking, toll, wash, fine, odometer, other

    /// What can be written down as something paid: everything but a bare reading.
    static let costKinds = allCases.filter { $0 != .odometer }
}

/// What fuel or charge is bought in. Quantities are stored as typed and never
/// converted; the unit only says what they mean.
nonisolated enum QuantityUnit: String, CaseIterable, Sendable {
    case liters, usGallons, imperialGallons, kilowattHours

    /// What the first fill on this device starts in: gallons where the region
    /// measures in US units, litres elsewhere (British pumps sell litres too).
    static var device: QuantityUnit {
        Locale.current.measurementSystem == .us ? .usGallons : .liters
    }
}
