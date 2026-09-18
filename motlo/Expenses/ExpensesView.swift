//
//  ExpensesView.swift
//  motlo
//
//  What the selected vehicle has cost: services, policies, tax and expenses
//  together, by period and by category.
//

import Charts
import MotloData
import MotloDomain
import SwiftData
import SwiftUI

struct ExpensesView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage("selectedVehicleID") private var selectedVehicleID = ""

    var body: some View {
        NavigationStack {
            if let vehicle = vehicles.selected(selectedVehicleID) {
                SpendingSummary(vehicle: vehicle)
                    .navigationTitle(vehicle.displayName)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbarTitleMenu {
                        VehicleSwitcher(vehicles: vehicles, current: vehicle, selectedVehicleID: $selectedVehicleID)
                    }
            } else {
                ContentUnavailableView("No vehicle yet", systemImage: "car",
                                       description: Text("Add your vehicle in the Garage first."))
            }
        }
    }
}

private enum Period: CaseIterable {
    case thisYear, lastTwelveMonths, allTime

    var title: LocalizedStringKey {
        switch self {
        case .thisYear: "This year"
        case .lastTwelveMonths: "12 months"
        case .allTime: "All time"
        }
    }
}

/// Where the money went: an expense's category, or the kind of record.
private enum SpendingCategory: Hashable {
    case record(RecordKind)
    case expense(ExpenseCategory)

    init(_ record: VehicleRecord) {
        self = record.kind == .expense ? .expense(record.expenseCategory ?? .other) : .record(record.kind)
    }

    var title: LocalizedStringResource {
        switch self {
        case let .record(kind): kind.title
        case let .expense(category): category.title
        }
    }
}

private struct SpendingSummary: View {
    let vehicle: Vehicle
    @State private var period = Period.thisYear
    @Query private var records: [VehicleRecord]

    init(vehicle: Vehicle) {
        self.vehicle = vehicle
        let id = vehicle.id
        _records = Query(filter: #Predicate<VehicleRecord> { $0.vehicle?.id == id && $0.amountMinor != nil })
    }

    private var currency: String { vehicle.country.currencyCode }
    private let calendar = Calendar.current

    var body: some View {
        List {
            Section {
                Picker("Period", selection: $period) {
                    ForEach(Period.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())

            if spent.isEmpty {
                ContentUnavailableView("No expenses yet", systemImage: "chart.pie",
                                       description: Text("Amounts from services, policies, tax and expenses add up here."))
                    .listRowBackground(Color.clear)
            } else {
                Section { totals }
                Section("Categories") {
                    ForEach(categories, id: \.category) { row in
                        CategoryRow(title: row.category.title, amount: row.amount,
                                    share: Double(row.amount) / Double(max(total, 1)), currency: currency)
                    }
                }
            }
        }
        .listSectionSpacing(.compact)
        .contentMargins(.top, 4, for: .scrollContent)
    }

    // MARK: - Totals

    private var totals: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Money.format(minor: total, currency: currency, wholeUnits: true))
                .font(.largeTitle.weight(.bold))
                .fontDesign(.rounded)
                .monospacedDigit()
            Text("\(Money.format(minor: total / max(1, monthsCovered), currency: currency, wholeUnits: true)) a month on average")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Chart(buckets, id: \.start) { bucket in
                BarMark(x: .value("Date", bucket.start, unit: bucketUnit),
                        y: .value("Amount", NSDecimalNumber(decimal: Money.decimal(minor: bucket.amount, currency: currency)).doubleValue))
                    .foregroundStyle(.tint)
                    .cornerRadius(4)
            }
            .chartYAxis(.hidden)
            .chartXAxis {
                AxisMarks(values: .stride(by: bucketUnit)) { _ in
                    AxisValueLabel(format: bucketUnit == .year ? .dateTime.year() : .dateTime.month(.narrow), centered: true)
                }
            }
            .frame(height: 120)
            .padding(.top, 12)
        }
        .padding(.vertical, 6)
    }

    // MARK: - Figures

    /// Records in the period, in the vehicle's currency.
    private var spent: [VehicleRecord] {
        records.filter { $0.currencyCode == currency && $0.date >= periodStart }
    }

    private var total: Int { spent.reduce(0) { $0 + ($1.amountMinor ?? 0) } }

    private var periodStart: Date {
        switch period {
        case .thisYear: calendar.dateInterval(of: .year, for: .now)?.start ?? .now
        case .lastTwelveMonths:
            calendar.date(byAdding: .month, value: -11, to: calendar.dateInterval(of: .month, for: .now)?.start ?? .now) ?? .now
        case .allTime: records.map(\.date).min().flatMap { calendar.dateInterval(of: .month, for: $0)?.start } ?? .now
        }
    }

    private var monthsCovered: Int {
        (calendar.dateComponents([.month], from: periodStart, to: .now).month ?? 0) + 1
    }

    private var bucketUnit: Calendar.Component { period == .allTime && monthsCovered > 24 ? .year : .month }

    /// One bar per month (per year for long histories), empty ones included.
    private var buckets: [(start: Date, amount: Int)] {
        var totals: [Date: Int] = [:]
        for record in spent {
            let start = calendar.dateInterval(of: bucketUnit, for: record.date)?.start ?? record.date
            totals[start, default: 0] += record.amountMinor ?? 0
        }
        var starts: [Date] = []
        var cursor = periodStart
        while cursor <= .now {
            starts.append(calendar.dateInterval(of: bucketUnit, for: cursor)?.start ?? cursor)
            cursor = calendar.date(byAdding: bucketUnit, value: 1, to: cursor) ?? .distantFuture
        }
        if period == .thisYear {
            // The rest of the year stays on the axis, empty.
            while let next = calendar.date(byAdding: .month, value: 1, to: starts.last ?? cursor),
                  calendar.isDate(next, equalTo: .now, toGranularity: .year) {
                starts.append(next)
            }
        }
        return starts.map { ($0, totals[$0] ?? 0) }
    }

    private var categories: [(category: SpendingCategory, amount: Int)] {
        Dictionary(grouping: spent, by: SpendingCategory.init)
            .map { ($0.key, $0.value.reduce(0) { $0 + ($1.amountMinor ?? 0) }) }
            .sorted { $0.amount > $1.amount }
    }
}

private struct CategoryRow: View {
    let title: LocalizedStringResource
    let amount: Int
    /// Of the period's total, 0...1.
    let share: Double
    let currency: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                Spacer()
                Text(Money.format(minor: amount, currency: currency, wholeUnits: true))
                    .fontWeight(.semibold)
                    .fontDesign(.rounded)
                    .monospacedDigit()
            }
            ProgressView(value: share)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}
