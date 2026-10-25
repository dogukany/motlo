//
//  RecordMonths.swift
//  motlo
//
//  A car's records, newest first, gathered by month for the Records tab:
//  every record, with or without a cost.
//

import Foundation

/// The records of one month, newest first.
struct RecordMonth {
    let start: Date
    let records: [VehicleRecord]

    /// What the month cost, from the records with a cost; nil when none has one,
    /// so a month of readings and unpriced work does not read as free.
    var total: Int? {
        records.contains { $0.amount != nil } ? records.total : nil
    }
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
