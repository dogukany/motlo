//
//  Garage.swift
//  MotloData
//
//  The vehicles as the screens hold them: oldest first, as `@Query(sort: \Vehicle.createdAt)`
//  returns them.
//

import Foundation
import MotloDomain

extension Array where Element == Vehicle {
    /// The vehicle with this stored id, or the first one when it is gone —
    /// deleted here or on another device.
    public func selected(_ id: String) -> Vehicle? {
        first { $0.id.uuidString == id } ?? first
    }

    /// Without Pro only the oldest vehicle can change.
    public func isLocked(_ vehicle: Vehicle, isPro: Bool) -> Bool {
        guard let position = firstIndex(where: { $0.id == vehicle.id }) else { return false }
        return FreePlan.isLocked(position: position, isPro: isPro)
    }
}
