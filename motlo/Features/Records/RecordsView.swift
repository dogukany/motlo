//
//  RecordsView.swift
//  motlo
//
//  Everything written down for the selected vehicle, newest first: what was
//  paid, what was done without a known cost, and the readings, a card for each
//  month with what was spent in it (records without a cost count for nothing)
//  on its label line, filtered by the chips at the top: only the kinds this car
//  has. A record opens in full, except a bare reading; any record is deleted
//  from its context menu. With more than one car, the car button switches.
//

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
                                VehicleMenu(vehicles: vehicles, current: vehicle, selectedVehicleID: $selectedVehicleID)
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

    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.currency) private var currency
    @Environment(AppRouter.self) private var router
    @Query private var records: [VehicleRecord]
    /// Nil shows every kind.
    @State private var filter: RecordKind?
    @State private var failure: PersistenceFailure?

    init(vehicle: Vehicle) {
        self.vehicle = vehicle
        let id = vehicle.id
        _records = Query(filter: #Predicate<VehicleRecord> { $0.vehicle?.id == id },
                         sort: [SortDescriptor(\.date, order: .reverse), SortDescriptor(\.createdAt, order: .reverse)])
    }

    var body: some View {
        Group {
            if records.isEmpty {
                EmptyState(title: "Nothing written down yet", systemImage: "doc.text",
                           detail: "What you pay, what's done for the car and its odometer readings appear here.") {
                    Button("Add Expense") { router.sheet = .expense(vehicle) }.emptyStateAction()
                }
            } else {
                history
            }
        }
        .background(Color.canvas)
        // A title over a list; with nothing to list, the empty screen says it
        // alone and sits where the Garage's does.
        .navigationTitle(records.isEmpty ? Text(verbatim: "") : Text("Records"))
        .navigationBarTitleDisplayMode(records.isEmpty ? .inline : .large)
        .persistenceAlert($failure)
        .pushDestinations()
    }

    /// The chips, then a card for each month: its name and what it cost on the
    /// card's label line, its records under it, as the Garage shows its own.
    private var history: some View {
        let shown = filter.map { kind in records.filter { $0.kind == kind } } ?? records
        return ScrollView {
            VStack(spacing: 16) {
                chips
                LazyVStack(spacing: 16) {
                    ForEach(shown.byMonth(), id: \.start) { month in
                        CardSection(title: monthTitle(month.start)) {
                            Text(verbatim: Money.format(month.total, currency: currency))
                                .foregroundStyle(Color.ink)
                                .figure()
                        } content: {
                            Rows(month.records) { row($0) }
                        }
                    }
                }
            }
            .padding(.top, 4)
            .padding(.bottom, 16)
        }
        .animation(reduceMotion ? nil : .default, value: shown.map(\.id))
        .overlay {
            if shown.isEmpty {
                ContentUnavailableView("Nothing here", systemImage: "line.3.horizontal.decrease.circle",
                                       description: Text("Nothing of this kind yet."))
            }
        }
    }

    /// "October", or "October 2025" before this year.
    private func monthTitle(_ start: Date) -> Text {
        let thisYear = Calendar.current.isDate(start, equalTo: .now, toGranularity: .year)
        return Text(start, format: thisYear ? .dateTime.month(.wide) : .dateTime.month(.wide).year())
    }

    @ViewBuilder
    private func row(_ record: VehicleRecord) -> some View {
        let label = RecordRow(record: record)
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .contentShape(.rect)
        // A bare reading has nothing more to show.
        if record.kind == .odometer {
            label.contextMenu { deleteButton(record) }
        } else {
            NavigationLink(value: record) { label }
                .buttonStyle(.plain)
                .contextMenu { deleteButton(record) }
        }
    }

    private func deleteButton(_ record: VehicleRecord) -> some View {
        Button("Delete", systemImage: "trash", role: .destructive) {
            do {
                try context.deleteAndSave(record)
            } catch {
                failure = PersistenceFailure(error, action: .delete)
            }
        }
    }

    /// All, then each kind this car has, in the kinds' own order. The chosen one
    /// stays even once nothing of its kind is left, so it can be cleared.
    private var chips: some View {
        let present = Set(records.map(\.kind))
        let kinds = RecordKind.allCases.filter { present.contains($0) || filter == $0 }
        return ScrollView(.horizontal) {
            HStack(spacing: 6) {
                chip(nil, title: Text("All"))
                ForEach(kinds, id: \.self) { chip($0, title: Text($0.title)) }
            }
        }
        .contentMargins(.horizontal, 16, for: .scrollContent)
        .scrollIndicators(.hidden)
    }

    private func chip(_ option: RecordKind?, title: Text) -> some View {
        Button {
            withAnimation(reduceMotion ? nil : .snappy) { filter = option }
        } label: {
            EntryChip(title: title, isSelected: filter == option)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(filter == option ? .isSelected : [])
    }
}
