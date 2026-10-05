//
//  ExpenseMonth.swift
//  motlo
//
//  Expenses grouped by calendar month for the Expenses list, each month with
//  what it adds up to. Amounts in different currencies are never added
//  together: a month's total is one sum per currency.
//

import Foundation

struct ExpenseMonth {
    let start: Date
    /// In the order they were given, which for the list is newest first.
    let expenses: [Expense]
    /// Currency code → sum in that currency's minor units.
    let totals: [String: Int]
}

extension Array where Element == Expense {
    /// Groups expenses already sorted newest first into their months, keeping that order.
    func byMonth(calendar: Calendar = .current) -> [ExpenseMonth] {
        var months: [(start: Date, expenses: [Expense])] = []
        for expense in self {
            let start = calendar.dateInterval(of: .month, for: expense.date)?.start ?? expense.date
            if let last = months.indices.last, months[last].start == start {
                months[last].expenses.append(expense)
            } else {
                months.append((start, [expense]))
            }
        }
        return months.map { month in
            let totals = month.expenses.reduce(into: [String: Int]()) { totals, expense in
                let currency = expense.vehicle?.currencyCode ?? ""
                totals[currency] = MinorUnits.add(totals[currency] ?? 0, expense.amountMinor)
            }
            return ExpenseMonth(start: month.start, expenses: month.expenses, totals: totals)
        }
    }
}
