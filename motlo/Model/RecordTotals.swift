//
//  RecordTotals.swift
//  motlo
//
//  What records add up to. Only records with a known cost count; each keeps
//  the currency it was paid in, and amounts in different currencies are never
//  added together: every total is one sum per currency.
//

import Foundation

nonisolated extension Array where Element == VehicleRecord {
    /// Currency code → sum in stored units (`Amount`), of the records with a cost.
    var totals: [String: Int] {
        reduce(into: [String: Int]()) { totals, record in
            guard let amount = record.amount, let currency = record.currencyCode else { return }
            totals[currency] = Amount.add(totals[currency] ?? 0, amount)
        }
    }
}
