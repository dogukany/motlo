//
//  SpendingView.swift
//  motlo
//
//  What the vehicle costs: the total for a period, what it averages a month,
//  one chart of how it is spread, and where the money actually went. It is a
//  tab of its own, and the Garage's figure pushes the same screen — spending is
//  a reading of the records, not a second set of them.
//

import Charts
import MotloData
import MotloDomain
import SwiftData
import SwiftUI

private enum Period: String, CaseIterable, Identifiable {
    case thisYear, twelveMonths, allTime

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .thisYear: "This year"
        case .twelveMonths: "12 months"
        case .allTime: "All time"
        }
    }
}

/// Where the money went: an expense's category, or the kind of record it was.
enum SpendingCategory: Hashable {
    case kind(RecordKind)
    case expense(ExpenseCategory)

    init(_ record: VehicleRecord) {
        self = record.kind == .expense ? .expense(record.expenseCategory ?? .other) : .kind(record.kind)
    }

    var title: LocalizedStringResource {
        switch self {
        case let .kind(kind): kind.title
        case let .expense(category): category.title
        }
    }

    var symbol: String {
        switch self {
        case let .kind(kind): kind.symbol
        case let .expense(category): category.symbol
        }
    }
}

/// The tab: which car, then what it costs.
struct ExpensesView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage("selectedVehicleID") private var selectedVehicleID = ""

    var body: some View {
        NavigationStack {
            if let vehicle = vehicles.selected(selectedVehicleID) {
                SpendingView(vehicle: vehicle)
                    .id(vehicle.id)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            VehicleMenuButton(vehicles: vehicles, current: vehicle,
                                              selectedVehicleID: $selectedVehicleID)
                        }
                    }
            } else {
                NoVehicle()
                    .navigationTitle("Expenses")
            }
        }
    }
}

struct SpendingView: View {
    let vehicle: Vehicle

    @Query private var records: [VehicleRecord]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var period = Period.thisYear

    private let calendar = Calendar.current

    init(vehicle: Vehicle) {
        self.vehicle = vehicle
        let id = vehicle.id
        _records = Query(filter: #Predicate<VehicleRecord> { $0.vehicle?.id == id && $0.amountMinor != nil },
                         sort: \.date, order: .reverse)
    }

    private var currency: String { vehicle.currencyCode }

    var body: some View {
        List {
            Section {
                Picker("Period", selection: $period) {
                    ForEach(Period.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(.init(top: 4, leading: 0, bottom: 4, trailing: 0))
            }

            if spent.isEmpty {
                Section {
                    ContentUnavailableView {
                        Label("Nothing spent yet", systemImage: "creditcard")
                    } description: {
                        Text("Amounts from services, fuel, policies, tax and expenses add up here.")
                    }
                    .listRowBackground(Color.clear)
                }
            } else {
                Section { totals }
                Section("Where it went") {
                    ForEach(categories, id: \.category) { row in
                        NavigationLink {
                            CategoryRecords(vehicle: vehicle, category: row.category,
                                            records: spent.filter { SpendingCategory($0) == row.category })
                        } label: {
                            CategoryRow(category: row.category, amount: row.amount,
                                        share: Double(row.amount) / Double(max(total, 1)), currency: currency)
                        }
                    }
                }
            }
        }
        .animation(reduceMotion ? nil : .default, value: period)
        .navigationTitle("Expenses")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Totals

    private var totals: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Money.format(total, currency: currency))
                    .font(.largeTitle.weight(.semibold))
                    .figure()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("\(Money.format(total / max(1, monthsCovered), currency: currency)) a month on average")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            chart
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }

    private var chart: some View {
        Chart(buckets, id: \.start) { bucket in
            BarMark(x: .value("Date", bucket.start, unit: bucketUnit),
                    y: .value("Amount", Money.decimal(bucket.amount, currency: currency)))
                .foregroundStyle(isCurrent(bucket.start) ? Color.accentColor : Color.accentColor.opacity(0.35))
                .cornerRadius(3)
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let amount = value.as(Decimal.self) {
                        Text(amount.formatted(.number.notation(.compactName)))
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: bucketUnit)) { _ in
                AxisValueLabel(format: bucketUnit == .year ? .dateTime.year() : .dateTime.month(.narrow),
                               centered: true)
            }
        }
        .frame(height: 140)
        .accessibilityHidden(true)
    }

    private func isCurrent(_ start: Date) -> Bool {
        calendar.isDate(start, equalTo: .now, toGranularity: bucketUnit)
    }

    // MARK: - Figures

    /// Records in the period, in the vehicle's currency.
    private var spent: [VehicleRecord] {
        records.filter { $0.currencyCode == currency && $0.date >= periodStart }
    }

    private var total: Int { spent.reduce(0) { $0 + ($1.amountMinor ?? 0) } }

    private var periodStart: Date {
        switch period {
        case .thisYear:
            calendar.dateInterval(of: .year, for: .now)?.start ?? .now
        case .twelveMonths:
            calendar.date(byAdding: .month, value: -11,
                          to: calendar.dateInterval(of: .month, for: .now)?.start ?? .now) ?? .now
        case .allTime:
            records.map(\.date).min().flatMap { calendar.dateInterval(of: .month, for: $0)?.start } ?? .now
        }
    }

    private var monthsCovered: Int {
        (calendar.dateComponents([.month], from: periodStart, to: .now).month ?? 0) + 1
    }

    private var bucketUnit: Calendar.Component { period == .allTime && monthsCovered > 24 ? .year : .month }

    /// One bar per month, or per year for a long history; empty ones included so
    /// the gaps are visible. This year runs to December.
    private var buckets: [(start: Date, amount: Int)] {
        var totals: [Date: Int] = [:]
        for record in spent {
            totals[bucketStart(record.date), default: 0] += record.amountMinor ?? 0
        }
        let end = period == .thisYear ? calendar.dateInterval(of: .year, for: .now)?.end ?? .now : Date.now
        var starts: [Date] = []
        var cursor = bucketStart(periodStart)
        while cursor < end {
            starts.append(cursor)
            cursor = calendar.date(byAdding: bucketUnit, value: 1, to: cursor) ?? end
        }
        return starts.map { ($0, totals[$0] ?? 0) }
    }

    private func bucketStart(_ date: Date) -> Date {
        calendar.dateInterval(of: bucketUnit, for: date)?.start ?? date
    }

    private var categories: [(category: SpendingCategory, amount: Int)] {
        Dictionary(grouping: spent, by: SpendingCategory.init)
            .map { ($0.key, $0.value.reduce(0) { $0 + ($1.amountMinor ?? 0) }) }
            .sorted { $0.amount > $1.amount }
    }
}

private struct CategoryRow: View {
    let category: SpendingCategory
    let amount: Int
    /// Of the period's total, 0...1.
    let share: Double
    let currency: String

    var body: some View {
        HStack(spacing: 12) {
            RowIcon(systemName: category.symbol)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(category.title)
                    Spacer(minLength: 8)
                    Text(Money.format(amount, currency: currency))
                        .font(.subheadline.weight(.medium))
                        .figure()
                }
                Capsule()
                    .fill(Color(.quaternarySystemFill))
                    .frame(height: 4)
                    .overlay(alignment: .leading) {
                        GeometryReader { proxy in
                            Capsule()
                                .fill(Color.accentColor)
                                .frame(width: proxy.size.width * share)
                        }
                    }
                    .accessibilityHidden(true)
            }
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}

/// What made up one category in the chosen period.
private struct CategoryRecords: View {
    let vehicle: Vehicle
    let category: SpendingCategory
    let records: [VehicleRecord]

    var body: some View {
        List {
            ForEach(records) { record in
                NavigationLink(value: record) { RecordRow(record: record) }
            }
        }
        .navigationTitle(Text(category.title))
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: VehicleRecord.self) { RecordDetailView(record: $0) }
    }
}
