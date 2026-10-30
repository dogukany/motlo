import Foundation

// What History lists and adds up: the filter, the months and days it gathers
// records in, and its summary. Worked out from the records, never stored.

/// What the list shows: all of it until something is chosen.
struct RecordFilter: Equatable {
    var period = RecordPeriod.all
    /// Empty: every kind.
    var kinds: Set<RecordKind> = []
    var withReceipt = false

    var isActive: Bool { self != RecordFilter() }

    /// Readings alone: what adds up is the distance, not a cost.
    var isReadingsOnly: Bool { kinds == [.odometer] }

    func includes(_ record: VehicleRecord) -> Bool {
        period.contains(record.date)
            && (kinds.isEmpty || kinds.contains(record.kind))
            && (!withReceipt || !(record.attachments ?? []).isEmpty)
    }
}

nonisolated enum RecordPeriod: CaseIterable, Sendable {
    case all, thisMonth, lastThreeMonths, thisYear, lastYear

    /// Calendar periods, the current one included: "last 3 months" is this
    /// month and the two before it. Nil for all time.
    func interval(now: Date = .now, calendar: Calendar = .current) -> DateInterval? {
        switch self {
        case .all:
            return nil
        case .thisMonth:
            return calendar.dateInterval(of: .month, for: now)
        case .lastThreeMonths:
            guard let month = calendar.dateInterval(of: .month, for: now),
                  let start = calendar.date(byAdding: .month, value: -2, to: month.start)
            else { return nil }
            return DateInterval(start: start, end: month.end)
        case .thisYear:
            return calendar.dateInterval(of: .year, for: now)
        case .lastYear:
            return calendar.date(byAdding: .year, value: -1, to: now).flatMap { calendar.dateInterval(of: .year, for: $0) }
        }
    }

    func contains(_ date: Date) -> Bool {
        interval().map { $0.contains(date) } ?? true
    }
}

/// Records of one month or one day, newest first.
struct RecordGroup {
    let start: Date
    let records: [VehicleRecord]

    var days: [RecordGroup] { records.grouped(by: .day) }
}

extension Array where Element == VehicleRecord {
    /// Records already newest first, gathered in that order.
    func grouped(by period: Calendar.Component) -> [RecordGroup] {
        let calendar = Calendar.current
        var groups: [(start: Date, records: [VehicleRecord])] = []
        for record in self {
            let start = calendar.dateInterval(of: period, for: record.date)?.start ?? record.date
            if let last = groups.indices.last, groups[last].start == start {
                groups[last].records.append(record)
            } else {
                groups.append((start, [record]))
            }
        }
        return groups.map { RecordGroup(start: $0.start, records: $0.records) }
    }
}

/// What the shown records cost (for readings alone, how far the car went) and
/// how many there are. With no period chosen, this year's, beside last year's.
struct HistorySummary {
    enum Figure {
        case cost(Int)
        /// In the car's unit.
        case distance(Int)
    }

    /// Nil when there is nothing to add up, so the summary never reads "₺0".
    let figure: Figure?
    let count: Int
    /// What last year cost, beside this year's while no period is chosen.
    let lastYear: (start: Date, cost: Int)?

    init(shown: [VehicleRecord], filter: RecordFilter, vehicle: Vehicle, now: Date = .now) {
        let byYear = filter.period == .all
        let thisYear = RecordPeriod.thisYear.interval(now: now)
        let lastYear = RecordPeriod.lastYear.interval(now: now)
        let counted = byYear ? shown.filter { thisYear?.contains($0.date) ?? false } : shown
        count = counted.count

        if filter.isReadingsOnly {
            let span: DateInterval? = switch filter.period {
            case .all, .thisYear: thisYear
            case .lastYear: lastYear
            default: nil
            }
            figure = span.flatMap(vehicle.distance(in:)).map(Figure.distance)
            self.lastYear = nil
        } else {
            figure = counted.costTotal.map(Figure.cost)
            if byYear, let lastYear, let cost = shown.filter({ lastYear.contains($0.date) }).costTotal {
                self.lastYear = (lastYear.start, cost)
            } else {
                self.lastYear = nil
            }
        }
    }
}
