//
//  RecentRecord.swift
//  motlo
//
//  What was written down for a car, in one list: its expenses and the readings
//  typed on their own, newest first, and by month for the Records tab.
//

import Foundation

nonisolated enum RecentRecord: Identifiable, Hashable {
    case expense(Expense)
    case reading(OdometerReading)

    var id: UUID {
        switch self {
        case let .expense(expense): expense.id
        case let .reading(reading): reading.id
        }
    }

    var date: Date {
        switch self {
        case let .expense(expense): expense.date
        case let .reading(reading): reading.date
        }
    }

    /// Same-day records newest entered first.
    fileprivate var order: (Date, Date) {
        switch self {
        case let .expense(expense): (expense.date, expense.createdAt)
        case let .reading(reading): (reading.date, reading.createdAt)
        }
    }
}

extension Vehicle {
    func recentRecords(limit: Int) -> [RecentRecord] {
        Array(RecentRecord.newestFirst(expenses ?? [], odometerReadings ?? []).prefix(limit))
    }
}

/// The records of one month, newest first.
struct RecordMonth {
    let start: Date
    let records: [RecentRecord]

    /// What the month cost; readings cost nothing.
    var totals: [String: Int] {
        records.compactMap { record -> Expense? in
            if case let .expense(expense) = record { return expense }
            return nil
        }.totals
    }
}

nonisolated extension RecentRecord {
    static func newestFirst(_ expenses: [Expense], _ readings: [OdometerReading]) -> [RecentRecord] {
        (expenses.map(RecentRecord.expense) + readings.map(RecentRecord.reading)).sorted { $0.order > $1.order }
    }
}

extension Array where Element == RecentRecord {
    /// Records already newest first, gathered into months in that order.
    func byMonth(calendar: Calendar = .current) -> [RecordMonth] {
        var months: [(start: Date, records: [RecentRecord])] = []
        for record in self {
            let start = calendar.dateInterval(of: .month, for: record.date)?.start ?? record.date
            if let last = months.indices.last, months[last].start == start {
                months[last].records.append(record)
            } else {
                months.append((start, [record]))
            }
        }
        return months.map { RecordMonth(start: $0.start, records: $0.records) }
    }
}
