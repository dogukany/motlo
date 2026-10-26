import SwiftData
import SwiftUI

struct RecordsView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage(PreferenceKey.selectedVehicleID) private var selectedVehicleID = ""
    @Environment(AppRouter.self) private var router

    var body: some View {
        NavigationStack {
            if let vehicle = vehicles.selected(selectedVehicleID) {
                RecordHistory(vehicle: vehicle)
                    .id(vehicle.id)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            AddMenu(vehicle: vehicle) { Label("Add", systemImage: "plus") }
                        }
                        if vehicles.count > 1 {
                            ToolbarItem(placement: .topBarLeading) {
                                Menu {
                                    VehicleSwitcher(vehicles: vehicles, current: vehicle,
                                                    selectedVehicleID: $selectedVehicleID)
                                } label: {
                                    Label(vehicle.displayName, systemImage: "car")
                                }
                            }
                        }
                    }
            } else {
                EmptyState(title: "No vehicle yet", systemImage: "car",
                           detail: "Add your car, then what you pay and do for it.") {
                    Button("Add Vehicle") { router.sheet = .vehicle(nil) }.emptyStateAction()
                }
            }
        }
    }
}

private struct RecordHistory: View {
    let vehicle: Vehicle

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.currency) private var currency
    @Environment(AppRouter.self) private var router
    /// Nil shows every kind.
    @State private var filter: RecordKind?

    var body: some View {
        let records = vehicle.sortedRecords
        Group {
            if records.isEmpty {
                EmptyState(title: "Nothing written down yet", systemImage: "doc.text",
                           detail: "What you pay, what's done for the car and its odometer readings appear here.") {
                    Button("Add Expense") { router.sheet = .expense(vehicle) }.emptyStateAction()
                }
            } else {
                history(records)
            }
        }
        .background(Color.canvas)
        // A title over a list; with nothing to list, the empty screen says it
        // alone and sits where the Garage's does.
        .navigationTitle(records.isEmpty ? Text(verbatim: "") : Text("Records"))
        .navigationBarTitleDisplayMode(records.isEmpty ? .inline : .large)
        .pushDestinations()
    }

    private func history(_ records: [VehicleRecord]) -> some View {
        let shown = filter.map { kind in records.filter { $0.kind == kind } } ?? records
        return ScrollView {
            VStack(spacing: 16) {
                chips(records)
                summary(shown)
                LazyVStack(spacing: 16) {
                    ForEach(shown.byMonth(), id: \.start) { month in
                        CardSection(title: monthTitle(month.start)) {
                            if let total = month.total {
                                Text(verbatim: Money.format(total, currency: currency))
                                    .foregroundStyle(Color.ink)
                                    .figure()
                            }
                        } content: {
                            ForEach(Array(month.days.enumerated()), id: \.element.start) { index, day in
                                if index > 0 { Rectangle().fill(Color.hairline).frame(height: 0.5).padding(.leading, 16) }
                                DayGroup(day: day)
                            }
                        }
                    }
                }
            }
            .padding(.top, 4)
            .padding(.bottom, 16)
        }
        .animation(reduceMotion ? nil : .default, value: shown.map(\.id))
        // The last of the chosen kind deleted: back to all of them.
        .onChange(of: shown.isEmpty) { _, isEmpty in
            if isEmpty { filter = nil }
        }
    }

    /// This year for the chosen chip: what it cost (for readings, how far the
    /// car went), how many records, and last year beside it. Left out when
    /// there is nothing to add up, so it never reads "₺0".
    @ViewBuilder
    private func summary(_ shown: [VehicleRecord]) -> some View {
        let now = Date.now
        let calendar = Calendar.current
        let thisYear = shown.filter { calendar.isDate($0.date, equalTo: now, toGranularity: .year) }
        let lastYearDate = calendar.date(byAdding: .year, value: -1, to: now) ?? now
        let lastYear = shown.filter { calendar.isDate($0.date, equalTo: lastYearDate, toGranularity: .year) }
        let figure: String? = if filter == .odometer {
            vehicle.distance(inYearOf: now).map(vehicle.distanceUnit.format)
        } else if thisYear.contains(where: { $0.amount != nil }) {
            Money.format(thisYear.total, currency: currency)
        } else {
            nil
        }
        if let figure {
            let year = now.formatted(.dateTime.year())
            CardSection(title: filter.map { Text(verbatim: "\(year) · ") + Text($0.title) } ?? Text(verbatim: year)) {
                EmptyView()
            } content: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: figure)
                        .font(.title.weight(.bold))
                        .foregroundStyle(Color.ink)
                        .figure()
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Group {
                        if filter != .odometer, lastYear.contains(where: { $0.amount != nil }) {
                            let previous = "\(lastYearDate.formatted(.dateTime.year())) \(Money.format(lastYear.total, currency: currency))"
                            Text("\(thisYear.count) records") + Text(verbatim: " · \(previous)")
                        } else {
                            Text("\(thisYear.count) records")
                        }
                    }
                    .font(.footnote)
                    .foregroundStyle(Color.inkMuted)
                    .figure()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.top, 2)
                .padding(.bottom, 12)
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// "October", or "October 2025" before this year.
    private func monthTitle(_ start: Date) -> Text {
        let thisYear = Calendar.current.isDate(start, equalTo: .now, toGranularity: .year)
        return Text(start, format: thisYear ? .dateTime.month(.wide) : .dateTime.month(.wide).year())
    }

    private func chips(_ records: [VehicleRecord]) -> some View {
        let present = Set(records.map(\.kind))
        let kinds = RecordKind.allCases.filter(present.contains)
        return ScrollView(.horizontal) {
            HStack(spacing: 6) {
                chip(nil, title: Text("All"))
                ForEach(kinds, id: \.self) { chip($0, title: Text($0.title)) }
            }
        }
        .contentMargins(.horizontal, 16, for: .scrollContent)
        .scrollIndicators(.hidden)
    }

    private func chip(_ option: RecordKind?, title: Text) -> some View {
        Chip(title: title, isSelected: filter == option) {
            withAnimation(reduceMotion ? nil : .snappy) { filter = option }
        }
    }
}

/// One day of a month, as on a bank statement: the day once on the left, its
/// records beside it.
private struct DayGroup: View {
    let day: RecordGroup

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                Text(day.start, format: .dateTime.day())
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color.ink)
                Text(day.start, format: .dateTime.weekday(.abbreviated))
                    .font(.caption2)
                    .foregroundStyle(Color.inkMuted)
            }
            .monospacedDigit()
            .frame(width: 32)
            .padding(.top, 9)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(day.start, format: .dateTime.day().month(.wide).weekday(.wide)))

            VStack(spacing: 0) {
                ForEach(Array(day.records.enumerated()), id: \.element.id) { index, record in
                    if index > 0 { Rectangle().fill(Color.hairline).frame(height: 0.5).padding(.leading, 48) }
                    RecordLink(record: record, showsDate: false)
                }
            }
        }
        .padding(.leading, 16)
    }
}

/// Records of one month or one day, newest first.
private struct RecordGroup {
    let start: Date
    let records: [VehicleRecord]

    /// Nil when nothing in the month has a cost, so readings alone don't read as free.
    var total: Int? {
        records.contains { $0.amount != nil } ? records.total : nil
    }

    var days: [RecordGroup] { records.grouped(by: .day) }
}

private extension Array where Element == VehicleRecord {
    func byMonth() -> [RecordGroup] { grouped(by: .month) }

    /// Records already newest first, gathered in that order.
    func grouped(by period: Calendar.Component, calendar: Calendar = .current) -> [RecordGroup] {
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
