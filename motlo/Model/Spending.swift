//
//  Spending.swift
//  motlo
//
//  What was spent, summed the ways the screens show it: by month, by currency
//  and by category. Amounts in different currencies are never added together;
//  a total is one sum per currency.
//

import Foundation

/// One expense as the sums see it.
nonisolated struct SpendingEntry: Hashable, Sendable {
    var date: Date
    var amountMinor: Int
    var currencyCode: String
    var category: ExpenseCategory
}

/// A sum per currency code, each in that currency's minor units.
typealias CurrencyTotals = [String: Int]

/// A calendar month of items, newest first, and what they add up to.
nonisolated struct SpendingMonth<Item> {
    let start: Date
    let items: [Item]
    let totals: CurrencyTotals
}

nonisolated extension SpendingMonth: Sendable where Item: Sendable {}

/// A category's part of a period. `.other` also holds everything outside the top few.
nonisolated struct CategoryShare: Hashable, Sendable {
    let category: ExpenseCategory
    let amountMinor: Int
}

nonisolated enum Spending {
    static func totals(_ entries: [SpendingEntry]) -> CurrencyTotals {
        entries.reduce(into: [:]) { $0[$1.currencyCode] = MinorUnits.add($0[$1.currencyCode] ?? 0, $1.amountMinor) }
    }

    /// Items grouped by calendar month, newest month first; inside a month newest
    /// first, and items on the same date keep the order they were given in.
    static func months<Item>(_ items: [Item], calendar: Calendar = .current,
                             entry: (Item) -> SpendingEntry) -> [SpendingMonth<Item>] {
        let dated = items.enumerated()
            .map { (offset: $0.offset, item: $0.element, entry: entry($0.element)) }
            .sorted { $0.entry.date != $1.entry.date ? $0.entry.date > $1.entry.date : $0.offset < $1.offset }

        var groups: [MonthGroup<Item>] = []
        for element in dated {
            let start = calendar.dateInterval(of: .month, for: element.entry.date)?.start ?? element.entry.date
            if let last = groups.indices.last, groups[last].start == start {
                groups[last].items.append(element.item)
                groups[last].entries.append(element.entry)
            } else {
                groups.append(MonthGroup(start: start, items: [element.item], entries: [element.entry]))
            }
        }
        return groups.map { SpendingMonth(start: $0.start, items: $0.items, totals: totals($0.entries)) }
    }

    private struct MonthGroup<Item> {
        let start: Date
        var items: [Item]
        var entries: [SpendingEntry]
    }

    /// The entries in the same month or year as `date`.
    static func within(_ entries: [SpendingEntry], same component: Calendar.Component, as date: Date,
                       calendar: Calendar = .current) -> [SpendingEntry] {
        entries.filter { calendar.isDate($0.date, equalTo: date, toGranularity: component) }
    }

    /// Where the money in one currency went: the `top` largest categories, largest
    /// first, then everything else — `.other` included — as one `.other` share.
    static func breakdown(_ entries: [SpendingEntry], currency: String, top: Int = 3) -> [CategoryShare] {
        var sums: [ExpenseCategory: Int] = [:]
        for entry in entries where entry.currencyCode == currency {
            sums[entry.category] = MinorUnits.add(sums[entry.category] ?? 0, entry.amountMinor)
        }
        let order = ExpenseCategory.allCases
        let ranked = sums
            .filter { $0.key != .other && $0.value > 0 }
            .sorted {
                $0.value != $1.value
                    ? $0.value > $1.value
                    : (order.firstIndex(of: $0.key) ?? 0) < (order.firstIndex(of: $1.key) ?? 0)
            }
        let shown = ranked.prefix(top).map { CategoryShare(category: $0.key, amountMinor: $0.value) }
        let rest = ranked.dropFirst(top).reduce(sums[.other] ?? 0) { MinorUnits.add($0, $1.value) }
        return rest > 0 ? shown + [CategoryShare(category: .other, amountMinor: rest)] : shown
    }
}
