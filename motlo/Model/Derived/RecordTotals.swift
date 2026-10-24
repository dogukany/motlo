//
//  RecordTotals.swift
//  motlo
//
//  What records add up to. Only records with a known cost count. Every amount
//  is in the one currency chosen in Settings, so they simply add up.
//

import Foundation

nonisolated extension Array where Element == VehicleRecord {
    /// The sum in stored units (`Amount`) of the records with a cost.
    var total: Int {
        reduce(0) { sum, record in Amount.add(sum, record.amount ?? 0) }
    }
}
