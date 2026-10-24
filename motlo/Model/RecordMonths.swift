//
//  RecordMonths.swift
//  motlo
//
//  What was written down for a car, newest first, and gathered by month for
//  the Records tab: every record, with or without a cost.
//

import Foundation

extension Vehicle {
    func recentRecords(limit: Int) -> [VehicleRecord] {
        Array(sortedRecords.prefix(limit))
    }
}

/// The records of one month, newest first.
struct RecordMonth {
    let start: Date
    let records: [VehicleRecord]

    /// What the month cost; records without a cost count for nothing.
    var totals: [String: Int] { records.totals }
}

extension Array where Element == VehicleRecord {
    /// Records already newest first, gathered into months in that order.
    func byMonth(calendar: Calendar = .current) -> [RecordMonth] {
        var months: [(start: Date, records: [VehicleRecord])] = []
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
