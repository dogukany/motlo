//
//  ExpenseTotals.swift
//  motlo
//
//  What expenses add up to. Every expense keeps the currency it was paid in,
//  and amounts in different currencies are never added together: every total
//  is one sum per currency.
//

import Foundation

nonisolated extension Array where Element == Expense {
    /// Currency code → sum in that currency's minor units.
    var totals: [String: Int] {
        reduce(into: [String: Int]()) { totals, expense in
            totals[expense.currencyCode] = MinorUnits.add(totals[expense.currencyCode] ?? 0, expense.amountMinor)
        }
    }
}
