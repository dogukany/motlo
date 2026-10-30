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
    @State private var filter = RecordFilter()
    @State private var search = ""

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
        .navigationTitle(records.isEmpty ? Text(verbatim: "") : Text("History"))
        .navigationBarTitleDisplayMode(records.isEmpty ? .inline : .large)
        .toolbar {
            if !records.isEmpty {
                ToolbarItem(placement: .topBarTrailing) { filterMenu(records) }
            }
        }
        // This car's records only, under the title as in Mail; the Search tab
        // looks through every car, its documents and reminders.
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Search records"))
        .pushDestinations()
    }

    private func history(_ records: [VehicleRecord]) -> some View {
        let query = search.trimmed
        let shown = records.filter { filter.includes($0) && (query.isEmpty || matches($0, query)) }
        return ScrollView {
            VStack(spacing: 16) {
                if filter.isActive { tokens }
                if shown.isEmpty {
                    CardSection(title: "Records") {
                        EmptyRow(title: "No records match", detail: "Try another period or kind.",
                                 action: "Clear Filters") {
                            set { $0 = RecordFilter() }
                            search = ""
                        }
                    }
                } else {
                    summary(shown)
                }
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
                                if index > 0 { Hairline(leading: 16) }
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
    }

    /// As the Search tab matches a record: its kind and its note.
    private func matches(_ record: VehicleRecord, _ query: String) -> Bool {
        [String(localized: record.kind.title), record.notes].contains { $0?.localizedCaseInsensitiveContains(query) == true }
    }

    private func set(_ change: (inout RecordFilter) -> Void) {
        withAnimation(reduceMotion ? nil : .snappy) { change(&filter) }
    }

    // MARK: - Filter

    /// iOS's filter button, as in Mail and Files: a period, any of the kinds
    /// the car has records of, and only those with a receipt. Filled while
    /// something is chosen. (2026-10-30: a row of kind chips chose one kind
    /// only and could not ask "last year's services".)
    private func filterMenu(_ records: [VehicleRecord]) -> some View {
        let present = Set(records.map(\.kind))
        return Menu {
            Picker(selection: Binding { filter.period } set: { period in set { $0.period = period } }) {
                ForEach(RecordPeriod.allCases, id: \.self) { Text($0.title).tag($0) }
            } label: {
                Text("Period")
            }
            .pickerStyle(.inline)
            Section("Kind") {
                ForEach(RecordKind.allCases.filter(present.contains), id: \.self) { kind in
                    Toggle(isOn: Binding { filter.kinds.contains(kind) } set: { isOn in
                        set { if isOn { $0.kinds.insert(kind) } else { $0.kinds.remove(kind) } }
                    }) {
                        Label { Text(kind.title) } icon: { Image(systemName: kind.systemImage) }
                    }
                }
            }
            Section {
                Toggle(isOn: Binding { filter.withReceipt } set: { isOn in set { $0.withReceipt = isOn } }) {
                    Label("With a Receipt", systemImage: "paperclip")
                }
            }
            if filter.isActive {
                Section {
                    Button("Clear Filters", systemImage: "xmark") { set { $0 = RecordFilter() } }
                }
            }
        } label: {
            Label("Filter", systemImage: filter.isActive
                  ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
        }
        // Several kinds are picked in one go.
        .menuActionDismissBehavior(.disabled)
    }

    /// What is chosen, each taken back with its cross.
    private var tokens: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                if filter.period != .all {
                    token(Text(filter.period.title)) { $0.period = .all }
                }
                if !filter.kinds.isEmpty {
                    token(Text(verbatim: filter.kindsTitle)) { $0.kinds = [] }
                }
                if filter.withReceipt {
                    token(Text("With a Receipt")) { $0.withReceipt = false }
                }
            }
        }
        .contentMargins(.horizontal, 16, for: .scrollContent)
        .scrollIndicators(.hidden)
    }

    private func token(_ title: Text, clear: @escaping (inout RecordFilter) -> Void) -> some View {
        Button { set(clear) } label: {
            HStack(spacing: 5) {
                title
                Image(systemName: "xmark").font(.caption2.weight(.bold))
            }
            .lineLimit(1)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Color.numberAccent)
            .padding(.horizontal, 12)
            .frame(height: 32)
            .background(Color.numberTint, in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Removes this filter"))
    }

    // MARK: - Summary

    /// What the chosen records cost (for readings alone, how far the car
    /// went) and how many there are. With no period, this year's, beside last
    /// year's. Left out when there is nothing to add up, so it never reads "₺0".
    @ViewBuilder
    private func summary(_ shown: [VehicleRecord]) -> some View {
        let now = Date.now
        let calendar = Calendar.current
        let lastYearDate = calendar.date(byAdding: .year, value: -1, to: now) ?? now
        let byYear = filter.period == .all
        let counted = byYear ? shown.filter { calendar.isDate($0.date, equalTo: now, toGranularity: .year) } : shown
        let lastYear = byYear ? shown.filter { calendar.isDate($0.date, equalTo: lastYearDate, toGranularity: .year) } : []
        let figure: String? = if filter.kinds == [.odometer] {
            switch filter.period {
            case .all, .thisYear: vehicle.distance(inYearOf: now).map(vehicle.distanceUnit.format)
            case .lastYear: vehicle.distance(inYearOf: lastYearDate).map(vehicle.distanceUnit.format)
            default: nil
            }
        } else if counted.contains(where: { $0.amount != nil }) {
            Money.format(counted.total, currency: currency)
        } else {
            nil
        }
        if let figure {
            let period = byYear ? Text(verbatim: now.formatted(.dateTime.year())) : Text(filter.period.title)
            CardSection(title: filter.kinds.isEmpty ? period : period + Text(verbatim: " · \(filter.kindsTitle)")) {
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
                        if filter.kinds != [.odometer], lastYear.contains(where: { $0.amount != nil }) {
                            let previous = "\(lastYearDate.formatted(.dateTime.year())) \(Money.format(lastYear.total, currency: currency))"
                            Text("\(counted.count) records") + Text(verbatim: " · \(previous)")
                        } else {
                            Text("\(counted.count) records")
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
}

/// What the list shows: all of it until something is chosen.
private struct RecordFilter: Equatable {
    var period = RecordPeriod.all
    /// Empty: every kind.
    var kinds: Set<RecordKind> = []
    var withReceipt = false

    var isActive: Bool { self != RecordFilter() }

    func includes(_ record: VehicleRecord) -> Bool {
        period.contains(record.date)
            && (kinds.isEmpty || kinds.contains(record.kind))
            && (!withReceipt || !(record.attachments ?? []).isEmpty)
    }

    /// "Fuel, Maintenance", in the kinds' own order.
    var kindsTitle: String {
        RecordKind.allCases.filter(kinds.contains).map { String(localized: $0.title) }.joined(separator: ", ")
    }
}

private enum RecordPeriod: CaseIterable {
    case all, thisMonth, lastThreeMonths, thisYear, lastYear

    var title: LocalizedStringResource {
        switch self {
        case .all: "All Time"
        case .thisMonth: "This Month"
        case .lastThreeMonths: "Last 3 Months"
        case .thisYear: "This Year"
        case .lastYear: "Last Year"
        }
    }

    /// Calendar periods, the current one included: "last 3 months" is this
    /// month and the two before it.
    func contains(_ date: Date, now: Date = .now, calendar: Calendar = .current) -> Bool {
        switch self {
        case .all:
            return true
        case .thisMonth:
            return calendar.isDate(date, equalTo: now, toGranularity: .month)
        case .lastThreeMonths:
            let thisMonth = calendar.dateInterval(of: .month, for: now)?.start ?? now
            let start = calendar.date(byAdding: .month, value: -2, to: thisMonth) ?? thisMonth
            return date >= start
        case .thisYear:
            return calendar.isDate(date, equalTo: now, toGranularity: .year)
        case .lastYear:
            let last = calendar.date(byAdding: .year, value: -1, to: now) ?? now
            return calendar.isDate(date, equalTo: last, toGranularity: .year)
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
                    if index > 0 { Hairline(leading: 48) }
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
