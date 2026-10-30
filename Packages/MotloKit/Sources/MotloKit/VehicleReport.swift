import Foundation

/// What a car cost over a year, or all its life. Worked out from its records, never stored.
public struct VehicleReport {
    /// Nil for every year.
    public let year: Int?
    public let total: Int
    /// Month by month for a year, year by year for all of it, oldest first.
    public let periods: [(start: Date, amount: Int)]
    /// Dearest first; kinds with no cost left out.
    public let byKind: [KindTotal]
    /// In the car's unit, when two readings say so.
    public let distance: Int?

    public struct KindTotal: Identifiable {
        public let kind: RecordKind
        public let amount: Int
        /// Of the report's total, 0 to 1.
        public let share: Double

        public var id: RecordKind { kind }
    }

    public var costPerDistance: Int? {
        guard let distance, distance > 0, total > 0 else { return nil }
        return total / distance
    }

    public init(vehicle: Vehicle, year: Int?) {
        let calendar = Calendar.current
        let all = vehicle.records ?? []
        let interval = year.flatMap { calendar.date(from: DateComponents(year: $0)) }
            .flatMap { calendar.dateInterval(of: .year, for: $0) }
        let records = interval.map { span in all.filter { span.contains($0.date) } } ?? all
        let total = records.total
        self.year = year
        self.total = total

        if let interval {
            let months = (0..<12).compactMap { calendar.date(byAdding: .month, value: $0, to: interval.start) }
            periods = months.map { (start: $0, amount: vehicle.spent(in: .month, of: $0)) }
        } else {
            let starts = Self.recordYears(of: vehicle).sorted().compactMap { calendar.date(from: DateComponents(year: $0)) }
            periods = starts.map { (start: $0, amount: vehicle.spent(in: .year, of: $0)) }
        }

        byKind = Dictionary(grouping: records, by: \.kind)
            .compactMap { kind, records in
                records.costTotal.map { KindTotal(kind: kind, amount: $0, share: Double($0) / Double(max(total, 1))) }
            }
            .sorted { $0.amount > $1.amount }

        distance = vehicle.distance(in: interval ?? DateInterval(start: .distantPast, end: .distantFuture))
    }

    /// The years to pick from: every year with a record, and this one; newest first.
    public static func years(of vehicle: Vehicle) -> [Int] {
        recordYears(of: vehicle).union([Calendar.current.component(.year, from: .now)]).sorted(by: >)
    }

    private static func recordYears(of vehicle: Vehicle) -> Set<Int> {
        Set((vehicle.records ?? []).map { Calendar.current.component(.year, from: $0.date) })
    }
}
