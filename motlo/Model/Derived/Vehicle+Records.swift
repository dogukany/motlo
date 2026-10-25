//
//  Vehicle+Records.swift
//  motlo
//
//  What a car's records add up to: newest first, what it cost in a month or
//  a year, and how far it has gone. The odometer is not stored: it is the
//  highest reading the car has in its records.
//

import Foundation

extension Vehicle {
    /// Newest first; same-day records newest entered first.
    var sortedRecords: [VehicleRecord] {
        (records ?? []).sorted { ($0.date, $0.createdAt) > ($1.date, $1.createdAt) }
    }

    /// The unit of the car's last fill, which the next one starts in.
    var lastQuantityUnit: QuantityUnit? {
        sortedRecords.lazy.compactMap(\.quantityUnit).first
    }

    /// What the vehicle cost in the calendar month of `date`.
    func spent(inMonthOf date: Date) -> Int {
        spent(in: .month, of: date)
    }

    /// What the vehicle cost in the calendar year of `date`.
    func spent(inYearOf date: Date) -> Int {
        spent(in: .year, of: date)
    }

    private func spent(in period: Calendar.Component, of date: Date) -> Int {
        (records ?? []).filter { Calendar.current.isDate($0.date, equalTo: date, toGranularity: period) }.total
    }

    /// How far it has gone: the highest reading in its records. Readings are
    /// only ever added, so two phones writing at once never overwrite each
    /// other, and an older reading never pulls it back.
    var odometer: Int? {
        datedReadings.map(\.value).max()
    }

    /// The day of the highest reading: how current `odometer` is.
    var odometerDate: Date? {
        guard let odometer else { return nil }
        return datedReadings.filter { $0.value == odometer }.map(\.date).max()
    }

    /// How far it went in the calendar month of `date`: the highest reading
    /// less the highest from before the month began. Nil without one from before.
    func distance(inMonthOf date: Date) -> Int? {
        guard let odometer,
              let start = Calendar.current.dateInterval(of: .month, for: date)?.start,
              let before = datedReadings.filter({ $0.date < start }).map(\.value).max()
        else { return nil }
        return max(0, odometer - before)
    }

    /// Every positive reading in its records, with its day.
    private var datedReadings: [(value: Int, date: Date)] {
        (records ?? []).compactMap { record in record.odometer.map { (value: $0, date: record.date) } }
            .filter { $0.value > 0 }
    }

    func recentRecords(limit: Int) -> [VehicleRecord] {
        Array(sortedRecords.prefix(limit))
    }
}
