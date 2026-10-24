//
//  Vehicle.swift
//  motlo
//
//  The car itself: what to call it, the currency its costs start in and the
//  unit its readings are counted in. Everything else hangs off it: what
//  happened to it (its records), its documents, its reminders and its trips,
//  all deleted with it.
//

import Foundation
import SwiftData

@Model
final class Vehicle {
    var id: UUID = UUID()
    var nickname: String?
    var make: String = ""
    var model: String?
    var modelYear: Int?
    var plate: String?
    /// The currency a new cost starts in. Each record keeps its own, so
    /// changing this never rewrites one already written down.
    var defaultCurrencyCode: String = "USD"
    /// A `DistanceUnit`, set from the device when the vehicle is added and kept:
    /// every reading of this vehicle is in it, whatever the phone's region is later.
    var distanceUnitRaw: String = DistanceUnit.kilometers.rawValue
    var createdAt: Date = Date.now

    @Relationship(deleteRule: .cascade, inverse: \VehicleRecord.vehicle)
    var records: [VehicleRecord]? = []
    @Relationship(deleteRule: .cascade, inverse: \Document.vehicle)
    var documents: [Document]? = []
    @Relationship(deleteRule: .cascade, inverse: \Reminder.vehicle)
    var reminders: [Reminder]? = []
    @Relationship(deleteRule: .cascade, inverse: \Trip.vehicle)
    var trips: [Trip]? = []

    init(make: String = "", defaultCurrencyCode: String = Vehicle.localCurrencyCode, distanceUnit: DistanceUnit = .device) {
        self.id = UUID()
        self.make = make
        self.defaultCurrencyCode = defaultCurrencyCode
        self.distanceUnitRaw = distanceUnit.rawValue
        self.createdAt = .now
    }
}

/// What a vehicle's readings are counted in. Readings are stored as typed and
/// never converted; the unit only says what they mean.
nonisolated enum DistanceUnit: String, CaseIterable, Sendable {
    case kilometers, miles

    /// What a vehicle added on this device starts in: its region's measurement system.
    static var device: DistanceUnit {
        Locale.current.measurementSystem == .metric ? .kilometers : .miles
    }
}

extension Vehicle {
    /// What a new vehicle starts in: whatever the owner's region spends.
    static var localCurrencyCode: String {
        Locale.current.currency?.identifier ?? "USD"
    }

    var distanceUnit: DistanceUnit { DistanceUnit(rawValue: distanceUnitRaw) ?? .kilometers }

    /// The nickname if there is one, otherwise the make and model, otherwise the plate.
    var displayName: String {
        if let nickname = nickname?.nonEmpty { return nickname }
        if !makeAndModel.isEmpty { return makeAndModel }
        return plate?.trimmed ?? ""
    }

    /// Make, model and year, without repeating whatever the name already says.
    var subtitle: String {
        let hasNickname = nickname?.nonEmpty != nil
        return [hasNickname ? makeAndModel : nil, modelYear.map(String.init)]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }

    private var makeAndModel: String {
        [make, model ?? ""].map(\.trimmed).filter { !$0.isEmpty }.joined(separator: " ")
    }
}
