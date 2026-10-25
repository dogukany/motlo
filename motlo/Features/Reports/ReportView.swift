//
//  ReportView.swift
//  motlo
//
//  A Pro screen, from the Garage's spending card: what a car cost in a year,
//  or all its life, chosen with the chips at the top. The total with how far
//  it went and what each kilometre cost, a bar for each month (each year for
//  all of it); what each kind cost and its share; and its fuel: how much, at
//  what price, and how much it burns between full tanks. Its records leave
//  from here as a spreadsheet or as a service history PDF.
//

import Charts
import SwiftUI

struct ReportView: View {
    let vehicle: Vehicle

    @Environment(\.currency) private var currency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Nil is every year.
    @State private var year: Int? = Calendar.current.component(.year, from: .now)

    var body: some View {
        let report = VehicleReport(vehicle: vehicle, year: year)
        ScrollView {
            VStack(spacing: 16) {
                chips
                totalCard(report)
                if !report.byKind.isEmpty { kindsCard(report) }
                if let fuel = report.fuel { fuelCard(fuel) }
            }
            .padding(.bottom, 24)
        }
        .background(Color.canvas)
        .navigationTitle("Report")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { exportMenu }
        }
    }

    // MARK: - Years

    /// Every year the car has records in, newest first, then all of them.
    private var years: [Int] {
        let calendar = Calendar.current
        let present = Set((vehicle.records ?? []).map { calendar.component(.year, from: $0.date) })
        return present.union([calendar.component(.year, from: .now)]).sorted(by: >)
    }

    private var chips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(years, id: \.self) { option in
                    chip(option, title: Text(verbatim: String(option)))
                }
                chip(nil, title: Text("All Time"))
            }
        }
        .contentMargins(.horizontal, 16, for: .scrollContent)
        .scrollIndicators(.hidden)
    }

    private func chip(_ option: Int?, title: Text) -> some View {
        Button {
            withAnimation(reduceMotion ? nil : .snappy) { year = option }
        } label: {
            EntryChip(title: title, isSelected: year == option)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(year == option ? .isSelected : [])
    }

    // MARK: - Cards

    private func totalCard(_ report: VehicleReport) -> some View {
        CardSection(title: "Spent") {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: Money.format(report.total, currency: currency))
                        .font(.largeTitle.weight(.bold))
                        .foregroundStyle(Color.ink)
                        .figure()
                    if let line = distanceLine(report) {
                        Text(verbatim: line).font(.footnote).foregroundStyle(Color.inkMuted)
                    }
                }
                chart(report)
            }
            .padding(.horizontal, 16)
            .padding(.top, 2)
            .padding(.bottom, 14)
        }
    }

    /// "12.400 km · ₺3,20 / km".
    private func distanceLine(_ report: VehicleReport) -> String? {
        guard let distance = report.distance else { return nil }
        let unit = vehicle.distanceUnit
        var parts = [unit.format(distance)]
        if let cost = report.costPerDistance {
            parts.append("\(Money.format(cost, currency: currency)) / \(unit.symbol)")
        }
        return parts.joined(separator: " · ")
    }

    private func chart(_ report: VehicleReport) -> some View {
        let byYear = report.year == nil
        return Chart(report.periods, id: \.start) { period in
            BarMark(
                x: .value("Period", period.start, unit: byYear ? .year : .month),
                y: .value("Spent", Amount.decimal(period.amount))
            )
            .foregroundStyle(Color.ink.opacity(period.amount > 0 ? 1 : 0.15))
            .clipShape(.capsule)
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: byYear ? .year : .month)) { _ in
                AxisValueLabel(format: byYear ? .dateTime.year() : .dateTime.month(.narrow), centered: true)
            }
        }
        .chartYAxis(.hidden)
        .frame(height: 120)
        .accessibilityLabel(Text("Spending by period"))
    }

    private func kindsCard(_ report: VehicleReport) -> some View {
        CardSection(title: "By Category") {
            Rows(report.byKind.map { KindShare(kind: $0.kind, amount: $0.amount) }) { share in
                HStack(spacing: 12) {
                    RowIcon(systemName: share.kind.systemImage)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(share.kind.title).font(.subheadline.weight(.semibold))
                        Text(verbatim: percent(share.amount, of: report.total))
                            .font(.footnote)
                            .foregroundStyle(Color.inkMuted)
                    }
                    Spacer(minLength: 8)
                    Text(verbatim: Money.format(share.amount, currency: currency))
                        .font(.subheadline.weight(.semibold))
                        .figure()
                }
                .foregroundStyle(Color.ink)
                .lineLimit(1)
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
            }
        }
    }

    private func percent(_ amount: Int, of total: Int) -> String {
        guard total > 0 else { return "" }
        return (Double(amount) / Double(total)).formatted(.percent.precision(.fractionLength(0)))
    }

    private func fuelCard(_ fuel: VehicleReport.Fuel) -> some View {
        CardSection(title: "Fuel") {
            VStack(spacing: 0) {
                if let consumption = fuel.consumption {
                    figure("Consumption", value: consumptionText(consumption, unit: fuel.unit))
                } else {
                    Text("Consumption shows once two full tanks have their odometer readings.")
                        .font(.footnote)
                        .foregroundStyle(Color.inkMuted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 6)
                }
                figure("Bought", value: fuel.unit.format(fuel.quantity))
                if let price = fuel.unitPrice {
                    figure("Average Price",
                           value: "\(Money.format(price, currency: currency)) / \(fuel.unit.symbol)")
                }
            }
            .padding(.bottom, 4)
        }
    }

    private func figure(_ title: LocalizedStringKey, value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(Color.inkMuted)
            Spacer(minLength: 8)
            Text(verbatim: value).fontWeight(.semibold).foregroundStyle(Color.ink).figure()
        }
        .font(.subheadline)
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
    }

    /// "6,4 L/100 km", "32,5 mpg".
    private func consumptionText(_ value: Double, unit: QuantityUnit) -> String {
        let number = value.formatted(.number.precision(.fractionLength(1)))
        let distance = vehicle.distanceUnit.symbol
        if unit.isGallon { return vehicle.distanceUnit == .miles ? "\(number) mpg" : "\(number) \(distance)/gal" }
        return "\(number) \(unit.symbol)/100 \(distance)"
    }

    // MARK: - Export

    private var exportMenu: some View {
        let export = RecordsExport(vehicle: vehicle, currency: currency)
        let name = vehicle.displayName
        return Menu {
            ShareLink(item: RecordsPDF(export: export),
                      preview: SharePreview(Text("Service History · \(name)"))) {
                Label("Service History (PDF)", systemImage: "doc.richtext")
            }
            ShareLink(item: RecordsCSV(export: export),
                      preview: SharePreview(Text("Records · \(name)"))) {
                Label("Spreadsheet (CSV)", systemImage: "tablecells")
            }
        } label: {
            Label("Export", systemImage: "square.and.arrow.up")
        }
    }
}

/// A kind's share, identified for the rows.
private struct KindShare: Identifiable {
    let kind: RecordKind
    let amount: Int
    var id: RecordKind { kind }
}
