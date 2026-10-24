//
//  Trip.swift
//  motlo
//
//  A journey in the car: from where to where, when it started and ended, the
//  readings at either end, and what happened on the way, the records that
//  point to it. One without an end is still under way; records written down
//  meanwhile go on it. Places are the owner's own words; their coordinates
//  are kept for when a map draws them.
//

import CoreLocation
import Foundation
import SwiftData

@Model
final class Trip {
    var id: UUID = UUID()
    /// The owner's own name for it, when the route is not enough.
    var name: String?
    var origin: String = ""
    var destination: String = ""
    var originLatitude: Double?
    var originLongitude: Double?
    var destinationLatitude: Double?
    var destinationLongitude: Double?
    var startDate: Date = Date.now
    /// Unset while it is under way.
    var endDate: Date?
    var startOdometer: Int?
    var endOdometer: Int?
    var notes: String?
    var createdAt: Date = Date.now

    // The inverse is declared on `Vehicle.trips`.
    @Relationship(deleteRule: .nullify)
    var vehicle: Vehicle?
    /// What happened on the way. The records stay if the trip goes.
    @Relationship(deleteRule: .nullify, inverse: \VehicleRecord.trip)
    var records: [VehicleRecord]? = []

    init(vehicle: Vehicle) {
        self.id = UUID()
        self.vehicle = vehicle
        self.createdAt = .now
    }
}

extension Trip {
    var isUnderWay: Bool { endDate == nil }

    /// "Ankara → İzmir".
    var route: String {
        [origin, destination].map(\.trimmed).filter { !$0.isEmpty }.joined(separator: " → ")
    }

    /// Its own name, otherwise the route.
    var title: String { name?.nonEmpty ?? route }

    /// How far it went, when both readings are there.
    var distance: Int? {
        guard let start = startOdometer, let end = endOdometer, end >= start else { return nil }
        return end - start
    }

    /// What was paid on the way, one sum per currency; records without a cost don't count.
    var spent: [String: Int] {
        (records ?? []).totals
    }
}

extension Trip {
    var originCoordinate: CLLocationCoordinate2D? {
        guard let latitude = originLatitude, let longitude = originLongitude else { return nil }
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var destinationCoordinate: CLLocationCoordinate2D? {
        guard let latitude = destinationLatitude, let longitude = destinationLongitude else { return nil }
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    /// Whether there is anything to put on the map.
    var isOnMap: Bool { originCoordinate != nil || destinationCoordinate != nil }
}
