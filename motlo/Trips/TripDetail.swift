//
//  TripDetail.swift
//  motlo
//
//  One trip in full: the map when its ends were found on it, the route and
//  what it cost, when it started and ended,
//  the readings and how far it went, then what was paid on the way, with the
//  way to add more. A trip under way is ended from here. Edited and deleted
//  from here too; its records stay when it goes.
//

import SwiftData
import SwiftUI

struct TripDetail: View {
    let trip: Trip

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var sheet: Sheet?
    @State private var confirmingDelete = false
    @State private var failure: PersistenceFailure?

    private enum Sheet: Identifiable {
        case edit, end, expense
        var id: Self { self }
    }

    var body: some View {
        List {
            if trip.isOnMap {
                Section {
                    TripMap(trip: trip)
                        .frame(height: 220)
                        .listRowInsets(EdgeInsets())
                }
            }
            Section { summary }
            Section {
                LabeledContent("Started", value: trip.startDate.formatted(date: .abbreviated, time: .shortened))
                if let end = trip.endDate {
                    LabeledContent("Ended", value: end.formatted(date: .abbreviated, time: .shortened))
                }
                if let start = trip.startOdometer {
                    LabeledContent("Odometer at Start", value: unit.format(start))
                }
                if let end = trip.endOdometer {
                    LabeledContent("Odometer at End", value: unit.format(end))
                }
                if let distance = trip.distance {
                    LabeledContent("Distance", value: unit.format(distance))
                }
            }
            if trip.isUnderWay {
                Section {
                    Button("End Trip", systemImage: "flag.checkered") { sheet = .end }
                } footer: {
                    Text("Expenses you add while it's under way go on this trip.")
                }
            }
            recordsSection
            if let notes = trip.notes {
                Section("Note") { Text(notes) }
            }
            Section {
                Button("Delete Trip", role: .destructive) { confirmingDelete = true }
            }
        }
        .navigationTitle(Text(verbatim: trip.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { sheet = .edit }
            }
        }
        .sheet(item: $sheet) { sheet in
            if let vehicle = trip.vehicle {
                switch sheet {
                case .edit: TripEditor(vehicle: vehicle, trip: trip)
                case .end: TripEditor(vehicle: vehicle, trip: trip, ending: true)
                case .expense: RecordEditor(vehicle: vehicle, trip: trip, requiresAmount: true)
                }
            }
        }
        .confirmationDialog("Delete this trip?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete Trip", role: .destructive) {
                do {
                    try context.deleteAndSave(trip)
                    dismiss()
                } catch {
                    failure = PersistenceFailure(error, action: .delete)
                }
            }
        } message: {
            Text("Records written down for it stay.")
        }
        .persistenceAlert($failure)
    }

    private var unit: DistanceUnit { trip.vehicle?.distanceUnit ?? .kilometers }

    /// The route, and what the trip cost, large.
    private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label {
                Text(verbatim: trip.name?.nonEmpty == nil ? trip.when : "\(trip.route) · \(trip.when)")
            } icon: {
                Image(systemName: "location")
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
            Text(verbatim: Money.format(trip.spent, fallback: trip.vehicle?.defaultCurrencyCode ?? ""))
                .font(.largeTitle.weight(.semibold))
                .figure()
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }

    private var recordsSection: some View {
        let records = (trip.records ?? []).sorted { ($0.date, $0.createdAt) > ($1.date, $1.createdAt) }
        return Section("Records") {
            ForEach(records, id: \.id) { record in
                NavigationLink { RecordDetail(record: record) } label: {
                    RecordRow(record: record)
                }
            }
            Button("Add Expense", systemImage: "plus") { sheet = .expense }
        }
    }
}
