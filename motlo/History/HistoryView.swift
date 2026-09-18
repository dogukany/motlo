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
                List {
                    ForEach(months, id: \.start) { month in
                        Section {
                            ForEach(month.records) { record in
                                Button { editing = record } label: {
                                    RecordRow(record: record, unit: vehicle.distanceUnit)
                                }
                                .foregroundStyle(.primary)
                                .swipeActions {
                                    Button("Delete", systemImage: "trash", role: .destructive) { context.delete(record) }
                                }
                            }
                        } header: {
                            Text(month.start, format: .dateTime.month(.wide).year())
                        }
                    }
                }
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
        HStack(spacing: 16) {
            DateBadge(date: record.date)
            VStack(alignment: .leading, spacing: 2) {
                Text(record.title)
                    .font(.body.weight(.semibold))
                    .lineLimit(2)
                if !details.isEmpty {
                    Text(details)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            if let amount = record.amountMinor, let currency = record.currencyCode {
                Text(Money.format(minor: amount, currency: currency))
                    .font(.subheadline.weight(.semibold))
                    .fontDesign(.rounded)
                    .monospacedDigit()
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    /// Where, at what mileage and, for obligations, until when.
    private var details: String {
        let until = [RecordKind.insurance, .inspection, .tax].contains(record.kind)
            ? record.nextDueDate.map { String(localized: "Until \($0.formatted(date: .abbreviated, time: .omitted))") }
            : nil
        return [record.providerName, record.mileage.map(unit.format), until]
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
