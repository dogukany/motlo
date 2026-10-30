import CoreLocation
import Foundation
import SwiftData

/// A drive from start to end: recorded live by GPS, or written down afterwards.
/// Its expenses are the records the owner put on it (`VehicleRecord.trip`);
/// it keeps no total and no readings of its own.
@Model
final class Trip {
    var id: UUID = UUID()
    var title: String?
    var startedAt: Date = Date.now
    /// Nil while under way.
    var endedAt: Date?
    /// Where it began and ended: a town or district, from Maps search or from
    /// the ends of the recorded route.
    var startPlace: String?
    var endPlace: String?
    /// In the vehicle's `distanceUnit`, as measured by GPS or typed.
    var distance: Double = 0
    /// Recorded live by GPS rather than written down afterwards: its route
    /// and distance are what was driven, not a directions estimate.
    var isRecorded: Bool = false
    /// Time on the move, without stops; recorded trips only.
    var drivingTime: TimeInterval = 0
    /// In the vehicle's `distanceUnit` per hour; recorded trips only.
    var topSpeed: Double = 0
    /// Recorded, or from Maps directions for a trip written down afterwards (`TripRoute`).
    @Attribute(.externalStorage) var route: Data?
    var createdAt: Date = Date.now

    @Relationship(deleteRule: .nullify)
    var vehicle: Vehicle?
    /// Deleting a trip keeps its expenses; only their link goes.
    @Relationship(deleteRule: .nullify, inverse: \VehicleRecord.trip)
    var records: [VehicleRecord]? = []

    init(vehicle: Vehicle, startedAt: Date = .now) {
        self.id = UUID()
        self.vehicle = vehicle
        self.startedAt = startedAt
        self.createdAt = .now
    }
}

extension Trip {
    var isUnderWay: Bool { endedAt == nil }

    var duration: TimeInterval { (endedAt ?? .now).timeIntervalSince(startedAt) }

    /// Over the time on the move, so a lunch stop doesn't drag it down.
    var averageSpeed: Double? {
        drivingTime >= 60 ? distance / (drivingTime / 3_600) : nil
    }

    var spent: Int { (records ?? []).total }

    /// Newest first, as everywhere.
    var sortedRecords: [VehicleRecord] {
        (records ?? []).sorted { ($0.date, $0.createdAt) > ($1.date, $1.createdAt) }
    }

    var coordinates: [CLLocationCoordinate2D] { route.map(TripRoute.unpack) ?? [] }
}

// MARK: - Route

/// Latitude and longitude pairs as raw doubles: a long drive is a few
/// thousand points, too many for one row each.
nonisolated enum TripRoute {
    static func pack(_ coordinates: [CLLocationCoordinate2D]) -> Data {
        var values = coordinates.flatMap { [$0.latitude, $0.longitude] }
        return Data(bytes: &values, count: values.count * MemoryLayout<Double>.size)
    }

    static func unpack(_ data: Data) -> [CLLocationCoordinate2D] {
        let values = data.withUnsafeBytes { Array($0.bindMemory(to: Double.self)) }
        return stride(from: 0, to: values.count - 1, by: 2).map {
            CLLocationCoordinate2D(latitude: values[$0], longitude: values[$0 + 1])
        }
    }
}

// MARK: - Vehicle's trips

extension Vehicle {
    /// Newest first.
    var sortedTrips: [Trip] {
        (trips ?? []).sorted { $0.startedAt > $1.startedAt }
    }

    /// One at a time: starting is offered only when none is under way.
    var tripUnderWay: Trip? {
        (trips ?? []).first(where: \.isUnderWay)
    }
}

extension DistanceUnit {
    var meters: Double {
        switch self {
        case .kilometers: 1_000
        case .miles: 1_609.344
        }
    }

    /// A speed from GPS, in metres per second, in this unit per hour.
    func perHour(_ metersPerSecond: Double) -> Double {
        metersPerSecond * 3_600 / meters
    }
}
