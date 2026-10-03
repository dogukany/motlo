//
//  Rules.swift
//  MotloDomain
//
//  Small rules the screens and the store share.
//

/// Sync is a Pro feature: with Pro the store mirrors to the owner's private
/// iCloud database, without it everything stays on this device.
public enum SyncPolicy {
    public static func isCloudEnabled(isPro: Bool) -> Bool { isPro }
}

/// A vehicle's reading after an expense: only ever forward. An older or
/// mistyped reading on an expense never pulls the vehicle back; the owner
/// corrects the vehicle itself in its editor.
public enum Odometer {
    public static func raised(current: Int?, by reading: Int?) -> Int? {
        guard let reading, reading > 0 else { return current }
        guard let current else { return reading }
        return max(current, reading)
    }
}
