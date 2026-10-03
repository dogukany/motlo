//
//  FreePlan.swift
//  MotloDomain
//
//  What motlo does without Pro: one vehicle, fully. Vehicles added under Pro
//  stay readable when it ends — nothing is ever deleted — but only the oldest
//  one can change until Pro is back. Deleting is always allowed.
//

public enum FreePlan {
    public static let vehicleLimit = 1

    /// Whether another vehicle can be added to `count` existing ones.
    public static func canAddVehicle(toExisting count: Int, isPro: Bool) -> Bool {
        isPro || count < vehicleLimit
    }

    /// Whether the vehicle at `position` (oldest first, from 0) is read-only.
    public static func isLocked(position: Int, isPro: Bool) -> Bool {
        !isPro && position >= vehicleLimit
    }
}
