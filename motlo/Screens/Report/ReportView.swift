import Charts
import MotloKit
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
            }
            .padding(.bottom, 24)
        }
        .background(Color.canvas)
        .sensoryFeedback(.selection, trigger: year)
        .navigationTitle("Report")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { exportMenu }
        }
    }

    // MARK: - Years

    private var chips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(VehicleReport.years(of: vehicle), id: \.self) { option in
                    chip(option, title: Text(verbatim: String(option)))
                }
                chip(nil, title: Text("All Time"))
            }
        }
        .contentMargins(.horizontal, 16, for: .scrollContent)
        .scrollIndicators(.hidden)
    }

    private func chip(_ option: Int?, title: Text) -> some View {
        Chip(title: title, isSelected: year == option) {
            withAnimation(reduceMotion ? nil : .snappy) { year = option }
        }
    }

    // MARK: - Cards

    private func totalCard(_ report: VehicleReport) -> some View {
        CardSection(title: "Spent") {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: Money.format(report.total, currency: currency))
                        .foregroundStyle(Color.ink)
                        .heroFigure()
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

    /// The Garage's bars, larger: grey, the period under way dark.
    private func chart(_ report: VehicleReport) -> some View {
        let byYear = report.year == nil
        return Chart(report.periods, id: \.start) { period in
            let isNow = Calendar.current.isDate(period.start, equalTo: .now, toGranularity: byYear ? .year : .month)
            BarMark(
                x: .value("Period", period.start, unit: byYear ? .year : .month),
                y: .value("Spent", Amount.decimal(period.amount)),
                width: .ratio(0.5)
            )
            .foregroundStyle(isNow ? Color.ink : period.amount > 0 ? Color.ink.opacity(0.22) : Color.tile)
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
            Rows(report.byKind) { row in
                HStack(spacing: 12) {
                    RowIcon(systemName: row.kind.systemImage)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.kind.title).font(.subheadline.weight(.semibold))
                        Text(verbatim: row.share.formatted(.percent.precision(.fractionLength(0))))
                            .font(.footnote)
                            .foregroundStyle(Color.inkMuted)
                    }
                    Spacer(minLength: 8)
                    Text(verbatim: Money.format(row.amount, currency: currency))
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

    // MARK: - Export

    private var exportMenu: some View {
        let export = RecordsExport(vehicle: vehicle, currency: currency)
        let name = vehicle.displayName
        return Menu {
            ShareLink(item: RecordsExport.PDF(export: export),
                      preview: SharePreview(Text("Service History · \(name)"))) {
                Label("Service History (PDF)", systemImage: "doc.richtext")
            }
            ShareLink(item: RecordsExport.CSV(export: export),
                      preview: SharePreview(Text("Records · \(name)"))) {
                Label("Spreadsheet (CSV)", systemImage: "tablecells")
            }
        } label: {
            Label("Export", systemImage: "square.and.arrow.up")
        }
    }
}
