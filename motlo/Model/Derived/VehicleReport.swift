//
//  VehicleReport.swift
//  motlo
//
//  What a car cost over a year (or all its life), worked out from its records
//  and never stored: the total, month by month (year by year for all of it),
//  by kind, how far it went and so what each kilometre cost, and its fuel:
//  how much, at what price, and how much it burns. Consumption is measured
//  the usual way, between two full tanks: the fuel put in after one full tank
//  up to the next, over the distance between them. Only records with a cost
//  count towards money; fuel counts in the unit most of it was bought in.
//

import Foundation

struct VehicleReport {
    /// The year it covers; nil for every year.
    let year: Int?
    let total: Int
    /// Month by month for a year, year by year for all of it, oldest first.
    let periods: [(start: Date, amount: Int)]
    /// What each kind cost, dearest first; kinds with no cost left out.
    let byKind: [(kind: RecordKind, amount: Int)]
    /// How far it went, in the car's unit, when two readings say so.
    let distance: Int?
    let fuel: Fuel?

    struct Fuel {
        let unit: QuantityUnit
        /// In `Quantity`'s thousandths.
        let quantity: Int
        /// What it cost, of the fills that have both a cost and a quantity.
        let unitPrice: Int?
        /// Fuel per 100 distance units, or distance per gallon; nil without
        /// two full tanks with readings.
        let consumption: Double?
    }

    /// What one distance unit cost.
    var costPerDistance: Int? {
        guard let distance, distance > 0, total > 0 else { return nil }
        return total / distance
    }

    init(vehicle: Vehicle, year: Int?) {
        let calendar = Calendar.current
        let all = vehicle.records ?? []
        let interval = year.flatMap { calendar.date(from: DateComponents(year: $0)) }
            .flatMap { calendar.dateInterval(of: .year, for: $0) }
        let records = interval.map { span in all.filter { span.contains($0.date) } } ?? all
        self.year = year
        total = records.total

        if let interval {
            let months = (0..<12).compactMap { calendar.date(byAdding: .month, value: $0, to: interval.start) }
            periods = months.map { month in
                let inMonth = records.filter { calendar.isDate($0.date, equalTo: month, toGranularity: .month) }
                return (start: month, amount: inMonth.total)
            }
        } else {
            let years = Set(all.map { calendar.component(.year, from: $0.date) }).sorted()
            let starts = years.compactMap { calendar.date(from: DateComponents(year: $0)) }
            periods = starts.map { start in
                let inYear = all.filter { calendar.isDate($0.date, equalTo: start, toGranularity: .year) }
                return (start: start, amount: inYear.total)
            }
        }

        let costed = Dictionary(grouping: records.filter { $0.amount != nil }, by: \.kind)
        let kinds: [(kind: RecordKind, amount: Int)] = costed.map { (kind: $0.key, amount: $0.value.total) }
        byKind = kinds.filter { $0.amount > 0 }.sorted { $0.amount > $1.amount }

        distance = Self.measureDistance(all: all, within: interval)
        fuel = Self.measureFuel(all: all, within: interval)
    }

    /// The highest reading in the period less the highest before it (or the
    /// lowest in it, for the first period the car has).
    private static func measureDistance(all: [VehicleRecord], within interval: DateInterval?) -> Int? {
        let readings = all.compactMap { record in record.odometer.map { (date: record.date, value: $0) } }
        let inside = interval.map { span in readings.filter { span.contains($0.date) } } ?? readings
        guard let top = inside.map(\.value).max() else { return nil }
        let before = interval.flatMap { span in readings.filter { $0.date < span.start }.map(\.value).max() }
        guard let bottom = before ?? inside.map(\.value).min(), top > bottom else { return nil }
        return top - bottom
    }

    private static func measureFuel(all: [VehicleRecord], within interval: DateInterval?) -> Fuel? {
        let fills = all.filter { $0.kind == .fuel && $0.quantity != nil && $0.quantityUnit != nil }
        // The unit most of it was bought in; a hybrid's other fills are left out.
        let units = Dictionary(grouping: fills.compactMap(\.quantityUnit), by: { $0 })
        guard let unit = units.max(by: { $0.value.count < $1.value.count })?.key else { return nil }
        let ofUnit = fills.filter { $0.quantityUnit == unit }
        let inside = interval.map { span in ofUnit.filter { span.contains($0.date) } } ?? ofUnit
        guard !inside.isEmpty else { return nil }

        let quantity = inside.compactMap(\.quantity).reduce(0, +)
        let priced = inside.filter { $0.amount != nil }
        let pricedQuantity = priced.compactMap(\.quantity).reduce(0, +)
        let unitPrice = pricedQuantity > 0
            ? Quantity.unitPrice(amount: priced.total, quantity: pricedQuantity) : nil

        // Between full tanks, in reading order; a segment counts in the period it ends in.
        let ordered = ofUnit.filter { $0.odometer != nil }
            .sorted { ($0.odometer ?? 0, $0.date) < ($1.odometer ?? 0, $1.date) }
        var burned = 0, driven = 0, poured = 0
        var lastFull: Int?
        for fill in ordered {
            guard let reading = fill.odometer, let amount = fill.quantity else { continue }
            if lastFull != nil { poured += amount }
            if fill.isFullTank {
                if let start = lastFull, reading > start, interval?.contains(fill.date) ?? true {
                    burned += poured
                    driven += reading - start
                }
                lastFull = reading
                poured = 0
            }
        }
        var consumption: Double?
        if burned > 0, driven > 0 {
            let fuel = Double(burned) / Double(Quantity.scale)
            consumption = unit.isGallon ? Double(driven) / fuel : fuel * 100 / Double(driven)
        }
        return Fuel(unit: unit, quantity: quantity, unitPrice: unitPrice, consumption: consumption)
    }
}

extension QuantityUnit {
    /// Gallons are read as distance per gallon (mpg); the rest per 100 distance units.
    var isGallon: Bool { self == .usGallons || self == .imperialGallons }
}
