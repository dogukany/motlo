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

    var systemImage: String {
        switch self {
        case let .record(kind): kind.systemImage
        case let .expense(category): category.systemImage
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
        ScrollView {
            VStack(spacing: 16) {
                Picker("Period", selection: $period) {
                    ForEach(Period.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)

                if spent.isEmpty {
                    ContentUnavailableView("No expenses yet", systemImage: "chart.pie",
                                           description: Text("Amounts from services, policies, tax and expenses add up here."))
                        .padding(.top, 40)
                } else {
                    totals
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Categories")
                            .font(.headline)
                            .padding(.horizontal, 4)
                        VStack(spacing: 0) {
                            ForEach(Array(categories.enumerated()), id: \.element.category) { index, row in
                                if index > 0 {
                                    Divider().padding(.leading, 66)
                                }
                                CategoryRow(category: row.category, amount: row.amount,
                                            share: Double(row.amount) / Double(max(total, 1)), currency: currency)
                            }
                        }
                        .card()
                    }
                }
            }
            .padding(16)
            .animation(.snappy, value: period)
        }
        .background(Color(.systemGroupedBackground))
    }

    // MARK: - Totals

    /// On the brand blue, like the Garage's header.
    private var totals: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Money.format(minor: total, currency: currency, wholeUnits: true))
                .font(.figures(40))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
            Text("\(Money.format(minor: total / max(1, monthsCovered), currency: currency, wholeUnits: true)) a month on average")
                .font(.subheadline)
                .opacity(0.85)
            Chart(buckets, id: \.start) { bucket in
                // The axis is hidden; minor units draw the same bars.
                BarMark(x: .value("Date", bucket.start, unit: bucketUnit), y: .value("Amount", bucket.amount))
                    .foregroundStyle(.white.opacity(isCurrent(bucket.start) ? 1 : 0.5))
                    .cornerRadius(4)
            }
            .chartYAxis(.hidden)
            .chartXAxis {
                AxisMarks(values: .stride(by: bucketUnit)) { _ in
                    AxisValueLabel(format: bucketUnit == .year ? .dateTime.year() : .dateTime.month(.narrow), centered: true)
                        .foregroundStyle(.white.opacity(0.75))
                }
            }
            .frame(height: 120)
            .padding(.top, 14)
        }
        .foregroundStyle(.white)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.brandGradient, in: .rect(cornerRadius: 26, style: .continuous))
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
    /// This year's axis runs to December.
    private var buckets: [(start: Date, amount: Int)] {
        var totals: [Date: Int] = [:]
        for record in spent {
            totals[bucketStart(record.date), default: 0] += record.amountMinor ?? 0
        }
        let end = period == .thisYear ? calendar.dateInterval(of: .year, for: .now)?.end ?? .now : .now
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
            Image(systemName: category.systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(.tint)
                .frame(width: 40, height: 40)
                .background(Color.accentColor.opacity(0.13), in: .rect(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(category.title)
                        .font(.body.weight(.semibold))
                    Spacer()
                    Text(Money.format(minor: amount, currency: currency, wholeUnits: true))
                        .font(.figures(18, relativeTo: .body))
                        .contentTransition(.numericText())
                }
                Capsule()
                    .fill(Color(.tertiarySystemFill))
                    .frame(height: 6)
                    .overlay(alignment: .leading) {
                        GeometryReader { proxy in
                            Capsule().fill(.tint).frame(width: proxy.size.width * share)
                        }
                    }
                    .animation(.snappy, value: share)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }
}
