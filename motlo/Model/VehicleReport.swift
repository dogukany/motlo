import Foundation

/// What a car cost over a year, or all its life. Worked out from its records, never stored.
struct VehicleReport {
    /// Nil for every year.
    let year: Int?
    let total: Int
    /// Month by month for a year, year by year for all of it, oldest first.
    let periods: [(start: Date, amount: Int)]
    /// Dearest first; kinds with no cost left out.
    let byKind: [(kind: RecordKind, amount: Int)]
    /// In the car's unit, when two readings say so.
    let distance: Int?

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
    }

    /// The highest reading in the period less the highest before it (or the
    /// lowest in it, for the car's first period).
    private static func measureDistance(all: [VehicleRecord], within interval: DateInterval?) -> Int? {
        let readings = all.compactMap { record in record.odometer.map { (date: record.date, value: $0) } }
        let inside = interval.map { span in readings.filter { span.contains($0.date) } } ?? readings
        guard let top = inside.map(\.value).max() else { return nil }
        let before = interval.flatMap { span in readings.filter { $0.date < span.start }.map(\.value).max() }
        guard let bottom = before ?? inside.map(\.value).min(), top > bottom else { return nil }
        return top - bottom
    }
}
