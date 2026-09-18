//
//  HistoryView.swift
//  motlo
//
//  Everything recorded for the selected vehicle, newest first, by month.
//  Tapping a record edits it; swiping deletes it.
//

import MotloData
import MotloDomain
import QuickLook
import SwiftData
import SwiftUI

struct HistoryView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage("selectedVehicleID") private var selectedVehicleID = ""

    var body: some View {
        NavigationStack {
            if let vehicle = vehicles.selected(selectedVehicleID) {
                RecordList(vehicle: vehicle)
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

private struct RecordList: View {
    let vehicle: Vehicle
    @Environment(\.modelContext) private var context
    @Environment(PremiumStore.self) private var premium
    @Query private var records: [VehicleRecord]
    @State private var editing: VehicleRecord?
    @State private var exported: URL?
    @State private var showingPaywall = false

    init(vehicle: Vehicle) {
        self.vehicle = vehicle
        let id = vehicle.id
        _records = Query(filter: #Predicate<VehicleRecord> { $0.vehicle?.id == id }, sort: \.date, order: .reverse)
    }

    var body: some View {
        Group {
            if records.isEmpty {
                ContentUnavailableView("Nothing recorded yet", systemImage: "clock.arrow.circlepath",
                                       description: Text("Services, renewals and expenses you add appear here."))
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(months, id: \.start) { month in
                            HStack(alignment: .firstTextBaseline) {
                                Text(month.start, format: .dateTime.month(.wide).year())
                                    .font(.headline)
                                Spacer()
                                if let total = total(of: month.records) {
                                    Text(total)
                                        .font(.figures(16, relativeTo: .subheadline))
                                        .foregroundStyle(.secondary)
                                        .contentTransition(.numericText())
                                }
                            }
                            .padding(.horizontal, 4)
                            .padding(.top, 12)
                            VStack(spacing: 0) {
                                ForEach(Array(month.records.enumerated()), id: \.element.id) { index, record in
                                    if index > 0 {
                                        Divider().padding(.leading, 66)
                                    }
                                    Button { editing = record } label: {
                                        RecordRow(record: record, unit: vehicle.distanceUnit)
                                    }
                                    .buttonStyle(.pressable)
                                    .contextMenu {
                                        Button("Delete", systemImage: "trash", role: .destructive) {
                                            withAnimation(.snappy) { context.delete(record) }
                                        }
                                    }
                                }
                            }
                            .card()
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
                }
                .background(Color(.systemGroupedBackground))
            }
        }
        .toolbar {
            if !records.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu("Export", systemImage: "square.and.arrow.up") {
                        Button("Service History PDF", systemImage: "doc.richtext") { export(Export.serviceHistory(of:)) }
                        Button("Records as CSV", systemImage: "tablecells") { export(Export.csv(of:)) }
                    }
                }
            }
        }
        .sheet(item: $editing) { RecordForm(record: $0) }
        .sheet(isPresented: $showingPaywall) { PaywallView() }
        // Quick Look shows the file and shares it.
        .quickLookPreview($exported)
    }

    /// What the month cost, in the vehicle's currency.
    private func total(of records: [VehicleRecord]) -> String? {
        let currency = vehicle.country.currencyCode
        let amounts = records.filter { $0.currencyCode == currency }.compactMap(\.amountMinor)
        return amounts.isEmpty ? nil : Money.format(minor: amounts.reduce(0, +), currency: currency, wholeUnits: true)
    }

    private func export(_ file: (Vehicle) -> URL?) {
        if premium.isPro {
            exported = file(vehicle)
        } else {
            showingPaywall = true
        }
    }

    /// Records are already newest first, so months come out in order.
    private var months: [(start: Date, records: [VehicleRecord])] {
        let calendar = Calendar.current
        var months: [(start: Date, records: [VehicleRecord])] = []
        for record in records {
            let start = calendar.dateInterval(of: .month, for: record.date)?.start ?? record.date
            if months.last?.start == start {
                months[months.count - 1].records.append(record)
            } else {
                months.append((start, [record]))
            }
        }
        return months
    }
}

private struct RecordRow: View {
    let record: VehicleRecord
    let unit: DistanceUnit

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(.tint)
                .frame(width: 40, height: 40)
                .background(Color.accentColor.opacity(0.13), in: .rect(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(record.title)
                    .font(.body.weight(.semibold))
                    .lineLimit(2)
                Text(details)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            if let amount = record.amountMinor, let currency = record.currencyCode {
                Text(Money.format(minor: amount, currency: currency, wholeUnits: true))
                    .font(.figures(18, relativeTo: .body))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private var icon: String {
        record.kind == .expense ? (record.expenseCategory ?? .other).systemImage : record.kind.systemImage
    }

    /// The day, or the period an obligation covers; then where and at what mileage.
    private var details: String {
        var day = record.date.formatted(.dateTime.day().month())
        if [RecordKind.insurance, .inspection, .tax].contains(record.kind), let end = record.nextDueDate {
            day += " – " + end.dayAndMonth
        }
        return [day, record.providerName, record.mileage.map(unit.format)]
            .compactMap { $0 }
            .joined(separator: " · ")
    }
}

extension VehicleRecord {
    /// What the record is, in the owner's words: the work done, the expense or the policy.
    var title: String {
        switch kind {
        case .insurance: String(localized: (coverage ?? .other).title)
        case .maintenance where !maintenanceItems.isEmpty:
            maintenanceItems.map { String(localized: $0.title) }.joined(separator: ", ")
        case .expense: String(localized: (expenseCategory ?? .other).title)
        default: String(localized: kind.title)
        }
    }
}
