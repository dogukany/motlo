//
//  FreePlan.swift
//  motlo
//
//  What motlo does without Pro: one vehicle, fully. Vehicles added under Pro
//  stay readable when it ends — nothing is ever deleted — but only the oldest
//  one can change until Pro is back. Deleting is always allowed.
//

nonisolated enum FreePlan {
    static let vehicleLimit = 1

    /// Whether another vehicle can be added to `count` existing ones.
    static func canAddVehicle(toExisting count: Int, isPro: Bool) -> Bool {
        isPro || count < vehicleLimit
    }

    /// Whether the vehicle at `position` (oldest first, from 0) is read-only.
    static func isLocked(position: Int, isPro: Bool) -> Bool {
        !isPro && position >= vehicleLimit
    }
}
