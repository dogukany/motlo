//
//  HistoryView.swift
//  motlo
//
//  Everything logged on the selected vehicle, newest first, by month. Filtered
//  by what kind of thing it was, searchable by where it happened or what was
//  written down.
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
                RecordHistory(vehicle: vehicle)
                    .id(vehicle.id)
                    .navigationTitle("History")
                    .toolbarTitleMenu {
                        VehicleSwitcher(vehicles: vehicles, current: vehicle, selectedVehicleID: $selectedVehicleID)
                    }
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            VehicleMenuButton(vehicles: vehicles, current: vehicle,
                                              selectedVehicleID: $selectedVehicleID)
                        }
                    }
            } else {
                NoVehicle()
                    .navigationTitle("History")
            }
        }
    }
}

/// Pushed from the history.
private enum HistoryRoute: Hashable {
    case spending
}

/// What the history is narrowed down to.
enum RecordFilter: String, CaseIterable, Identifiable {
    case all, service, fuel, spending, obligations

    var id: String { rawValue }

    var title: LocalizedStringResource {
        switch self {
        case .all: "All"
        case .service: "Service & repairs"
        case .fuel: "Fuel"
        case .spending: "Expenses"
        case .obligations: "Inspection, insurance & tax"
        }
    }

    var symbol: String {
        switch self {
        case .all: "line.3.horizontal.decrease"
        case .service: "wrench.and.screwdriver"
        case .fuel: "fuelpump"
        case .spending: "creditcard"
        case .obligations: "checkmark.seal"
        }
    }

    func matches(_ kind: RecordKind) -> Bool {
        switch self {
        case .all: true
        case .service: kind == .maintenance || kind == .repair || kind == .other
        case .fuel: kind == .fuel
        case .spending: kind == .expense
        case .obligations: kind.isObligation
        }
    }
}

private struct RecordHistory: View {
    let vehicle: Vehicle

    @Environment(\.modelContext) private var context
    @Environment(PremiumStore.self) private var premium
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var records: [VehicleRecord]
    @State private var filter = RecordFilter.all
    @State private var search = ""
    @State private var exported: URL?
    @State private var showingPaywall = false
    @Distance private var unit

    init(vehicle: Vehicle) {
        self.vehicle = vehicle
        let id = vehicle.id
        _records = Query(filter: #Predicate<VehicleRecord> { $0.vehicle?.id == id },
                         sort: \.date, order: .reverse)
    }

    var body: some View {
        Group {
            if records.isEmpty {
                ContentUnavailableView {
                    Label("Nothing logged yet", systemImage: "list.bullet.rectangle")
                } description: {
                    Text("Services, fuel, expenses and renewals you log appear here.")
                }
            } else {
                list
            }
        }
        .toolbar {
            if !records.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink(value: HistoryRoute.spending) {
                        Label("Expenses", systemImage: "chart.bar")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) { filterMenu }
                ToolbarItem(placement: .topBarTrailing) { exportMenu }
            }
        }
        .navigationDestination(for: VehicleRecord.self) { RecordDetailView(record: $0) }
        .navigationDestination(for: HistoryRoute.self) { _ in SpendingView(vehicle: vehicle) }
        .sheet(isPresented: $showingPaywall) { PaywallView() }
        // Quick Look shows the file and shares it.
        .quickLookPreview($exported)
    }

    private var list: some View {
        List {
            ForEach(months, id: \.start) { month in
                Section {
                    ForEach(month.records) { record in
                        NavigationLink(value: record) { RecordRow(record: record) }
                            .swipeActions(edge: .trailing) {
                                Button("Delete", systemImage: "trash", role: .destructive) {
                                    context.delete(record)
                                }
                            }
                    }
                } header: {
                    HStack {
                        Text(month.start, format: .dateTime.month(.wide).year())
                        Spacer()
                        if let total = total(of: month.records) {
                            Text(total).figure()
                        }
                    }
                }
            }
        }
        .animation(reduceMotion ? nil : .default, value: filtered.map(\.id))
        .searchable(text: $search, prompt: Text("Search history"))
        .overlay {
            if filtered.isEmpty {
                if search.isEmpty {
                    ContentUnavailableView("Nothing here", systemImage: filter.symbol,
                                           description: Text("No records of this kind yet."))
                } else {
                    ContentUnavailableView.search(text: search)
                }
            }
        }
    }

    private var filterMenu: some View {
        Menu {
            Picker("Filter", selection: $filter) {
                ForEach(RecordFilter.allCases) { option in
                    Label(String(localized: option.title), systemImage: option.symbol).tag(option)
                }
            }
        } label: {
            Label("Filter", systemImage: filter == .all
                  ? "line.3.horizontal.decrease.circle"
                  : "line.3.horizontal.decrease.circle.fill")
        }
    }

    private var exportMenu: some View {
        Menu {
            Button("Service History PDF", systemImage: "doc.richtext") {
                export { Export.serviceHistory(of: $0, unit: unit) }
            }
            Button("Records as CSV", systemImage: "tablecells") { export(Export.csv(of:)) }
        } label: {
            Label("Export", systemImage: "square.and.arrow.up")
        }
    }

    private func export(_ file: (Vehicle) -> URL?) {
        if premium.isPro {
            exported = file(vehicle)
        } else {
            showingPaywall = true
        }
    }

    // MARK: - Grouping

    private var filtered: [VehicleRecord] {
        records.filter { record in
            guard filter.matches(record.kind) else { return false }
            guard !search.isEmpty else { return true }
            return [record.title, record.providerName ?? "", record.notes ?? ""]
                .contains { $0.localizedCaseInsensitiveContains(search) }
        }
    }

    /// Records are already newest first, so the months come out in order.
    private var months: [(start: Date, records: [VehicleRecord])] {
        let calendar = Calendar.current
        var months: [(start: Date, records: [VehicleRecord])] = []
        for record in filtered {
            let start = calendar.dateInterval(of: .month, for: record.date)?.start ?? record.date
            if months.last?.start == start {
                months[months.count - 1].records.append(record)
            } else {
                months.append((start, [record]))
            }
        }
        return months
    }

    private func total(of records: [VehicleRecord]) -> String? {
        let currency = vehicle.currencyCode
        let amounts = records.filter { $0.currencyCode == currency }.compactMap(\.amountMinor)
        return amounts.isEmpty ? nil : Money.format(amounts.reduce(0, +), currency: currency)
    }
}
