//
//  VehicleSelection.swift
//  motlo
//
//  The vehicles as the screens hold them: oldest first, as `@Query(sort: \Vehicle.createdAt)`
//  returns them.
//

import Foundation

extension Array where Element == Vehicle {
    /// The vehicle with this stored id, or the first one when it is gone.
    func selected(_ id: String) -> Vehicle? {
        first { $0.id.uuidString == id } ?? first
    }
}
