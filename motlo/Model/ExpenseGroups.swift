//
//  ExpenseGroups.swift
//  motlo
//
//  Expenses gathered for the Expenses list: by month, and what they add up
//  to. Amounts in different currencies are never added together: every total
//  is one sum per currency.
//

import Foundation

/// The expenses of one month (or any other calendar span), newest first.
struct ExpenseGroup {
    let start: Date
    let expenses: [Expense]

    var totals: [String: Int] { expenses.totals }
}

extension Array where Element == Expense {
    /// Currency code → sum in that currency's minor units.
    var totals: [String: Int] {
        reduce(into: [String: Int]()) { totals, expense in
            let currency = expense.vehicle?.currencyCode ?? ""
            totals[currency] = MinorUnits.add(totals[currency] ?? 0, expense.amountMinor)
        }
    }

    /// Groups expenses already sorted newest first into months (or days), keeping that order.
    func grouped(by span: Calendar.Component, calendar: Calendar = .current) -> [ExpenseGroup] {
        var groups: [(start: Date, expenses: [Expense])] = []
        for expense in self {
            let start = calendar.dateInterval(of: span, for: expense.date)?.start ?? expense.date
            if let last = groups.indices.last, groups[last].start == start {
                groups[last].expenses.append(expense)
            } else {
                groups.append((start, [expense]))
            }
        }
        return groups.map { ExpenseGroup(start: $0.start, expenses: $0.expenses) }
    }
}
