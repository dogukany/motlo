import MotloKit
import SwiftUI

struct RecordsView: View {
    var body: some View {
        VehicleTab(emptyDetail: "Add your car, then what you pay and do for it.") { vehicle in
            RecordHistory(vehicle: vehicle)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        AddMenu(vehicle: vehicle) { Label("Add", systemImage: "plus") }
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
    @State private var deleting: VehicleRecord?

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
        // With nothing to list, the empty screen says it alone.
        .navigationTitle(records.isEmpty ? Text(verbatim: "") : Text("History"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !records.isEmpty {
                ToolbarItem(placement: .topBarTrailing) { filterMenu(records) }
            }
        }
        // The records only, under the title as in Mail; the Search tab also
        // looks through the car's documents and reminders.
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Search records"))
        .pushDestinations()
    }

    /// iOS's own list, drawn as the app's cards (a slice of the month's card
    /// behind each row), so a record is deleted with a swipe as in Mail;
    /// the swipe asks first, as every delete does.
    private func history(_ records: [VehicleRecord]) -> some View {
        let query = search.trimmed
        let shown = records.filter { filter.includes($0) && (query.isEmpty || $0.matches(query)) }
        return List {
            Group {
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
            }
            .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 12, trailing: 0))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            ForEach(shown.grouped(by: .month), id: \.start) { month in
                Section { monthRows(month) }
            }
        }
        .listStyle(.plain)
        .listSectionSpacing(16)
        .scrollContentBackground(.hidden)
        .contentMargins(.bottom, 16, for: .scrollContent)
        .environment(\.defaultMinListRowHeight, 0)
        .confirmsDelete($deleting)
        .sensoryFeedback(.selection, trigger: filter)
        .animation(reduceMotion ? nil : .default, value: shown.map(\.id))
    }

    /// The month's label row, then its records by day: the day once, on the
    /// first of its records.
    @ViewBuilder
    private func monthRows(_ month: RecordGroup) -> some View {
        HStack(alignment: .firstTextBaseline) {
            monthTitle(month.start)
                .foregroundStyle(Color.inkMuted)
            Spacer(minLength: 8)
            if let total = month.records.costTotal {
                Text(verbatim: Money.format(total, currency: currency))
                    .foregroundStyle(Color.ink)
                    .figure()
            }
        }
        .font(.footnote.weight(.semibold))
        .padding(.top, 14)
        .padding(.bottom, 4)
        .listRowInsets(EdgeInsets(top: 0, leading: 32, bottom: 0, trailing: 32))
        .listRowBackground(MonthCard(isFirst: true, isLast: false))
        .listRowSeparator(.hidden)
        let last = month.records.last?.id
        ForEach(month.days, id: \.start) { day in
            ForEach(day.records) { record in
                RecordListRow(record: record, day: record.id == day.records.first?.id ? day.start : nil,
                              endsDay: record.id == day.records.last?.id)
                    .listRowInsets(EdgeInsets(top: 0, leading: 32, bottom: 0, trailing: 32))
                    .listRowBackground(MonthCard(isFirst: false, isLast: record.id == last))
                    .listRowSeparator(record.id == last ? .hidden : .visible, edges: .bottom)
                    .listRowSeparator(.hidden, edges: .top)
                    .listRowSeparatorTint(Color.hairline)
                    .alignmentGuide(.listRowSeparatorTrailing) { $0[.trailing] }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button("Delete", systemImage: "trash") { deleting = record }
                            .tint(.red)
                    }
            }
        }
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

    /// Left out when there is nothing to add up, so it never reads "₺0".
    @ViewBuilder
    private func summary(_ shown: [VehicleRecord]) -> some View {
        let summary = HistorySummary(shown: shown, filter: filter, vehicle: vehicle)
        if let figure = summary.figure {
            let period = filter.period == .all ? Text(verbatim: Date.now.formatted(.dateTime.year())) : Text(filter.period.title)
            CardSection(title: filter.kinds.isEmpty ? period : period + Text(verbatim: " · \(filter.kindsTitle)")) {
                EmptyView()
            } content: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: format(figure))
                        .foregroundStyle(Color.ink)
                        .heroFigure()
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Group {
                        if let lastYear = summary.lastYear {
                            let year = lastYear.start.formatted(.dateTime.year())
                            Text("\(summary.count) records")
                                + Text(verbatim: " · \(year) \(Money.format(lastYear.cost, currency: currency))")
                        } else {
                            Text("\(summary.count) records")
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

    private func format(_ figure: HistorySummary.Figure) -> String {
        switch figure {
        case let .cost(amount): Money.format(amount, currency: currency)
        case let .distance(distance): vehicle.distanceUnit.format(distance)
        }
    }

    /// "October", or "October 2025" before this year.
    private func monthTitle(_ start: Date) -> Text {
        let thisYear = Calendar.current.isDate(start, equalTo: .now, toGranularity: .year)
        return Text(start, format: thisYear ? .dateTime.month(.wide) : .dateTime.month(.wide).year())
    }
}

/// A record as on a bank statement: the day once on the left, on the first
/// of that day's records. The separator under the day's last runs from the
/// day column, between its records from the record.
private struct RecordListRow: View {
    let record: VehicleRecord
    let day: Date?
    let endsDay: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Group {
                if let day {
                    VStack(spacing: 0) {
                        Text(day, format: .dateTime.day())
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(Color.ink)
                        Text(day, format: .dateTime.weekday(.abbreviated))
                            .font(.caption2)
                            .foregroundStyle(Color.inkMuted)
                    }
                    .monospacedDigit()
                    .padding(.top, 9)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(day, format: .dateTime.day().month(.wide).weekday(.wide)))
                } else {
                    Color.clear.frame(height: 1)
                }
            }
            .frame(width: 32)
            .alignmentGuide(.listRowSeparatorLeading) { endsDay ? $0[.leading] : $0[.trailing] + 12 }

            RecordRow(record: record, showsDate: false)
                .padding(.vertical, 11)
        }
        .contentShape(.rect)
        // A link without iOS's chevron: rows here carry no arrow.
        .background {
            if record.kind != .odometer {
                NavigationLink(value: record) { EmptyView() }.opacity(0)
            }
        }
    }
}

/// The slice of a month's card behind one row: rounded at the top for the
/// month's label, at the bottom for its last record.
private struct MonthCard: View {
    let isFirst: Bool
    let isLast: Bool

    var body: some View {
        UnevenRoundedRectangle(topLeadingRadius: isFirst ? 16 : 0, bottomLeadingRadius: isLast ? 16 : 0,
                               bottomTrailingRadius: isLast ? 16 : 0, topTrailingRadius: isFirst ? 16 : 0,
                               style: .continuous)
            .fill(Color.surface)
            .padding(.horizontal, 16)
            .padding(.bottom, isLast ? 4 : 0)
    }
}
