//
//  SearchView.swift
//  motlo
//
//  One search over everything written down, on every car: trips by name or
//  place; documents by name, kind, issuer or number; reminders by name or
//  note; records by kind, note, or the document or trip they belong to. The field
//  is the tab bar's own; on iOS 26 Search stands apart from the bar.
//

import SwiftData
import SwiftUI

struct SearchView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @Query(sort: [
        SortDescriptor(\VehicleRecord.date, order: .reverse),
        SortDescriptor(\VehicleRecord.createdAt, order: .reverse),
    ])
    private var records: [VehicleRecord]
    @Query(sort: \Trip.startDate, order: .reverse) private var trips: [Trip]
    @Query(sort: \Document.createdAt, order: .reverse) private var documents: [Document]
    @Query(sort: \Reminder.createdAt, order: .reverse) private var reminders: [Reminder]
    /// What is typed in the tab bar's search field.
    @Binding var text: String

    /// Enough to find a thing; Records has the whole history.
    private static let recordLimit = 50

    var body: some View {
        NavigationStack {
            results
                .navigationTitle("Search")
                .navigationDestination(for: VehicleRecord.self) { RecordDetail(record: $0) }
                .navigationDestination(for: Trip.self) { TripDetail(trip: $0) }
                .navigationDestination(for: Document.self) { DocumentDetail(document: $0) }
                .navigationDestination(for: Reminder.self) { ReminderDetail(reminder: $0) }
        }
    }

    @ViewBuilder
    private var results: some View {
        let query = text.trimmed
        if query.isEmpty {
            ContentUnavailableView("Search everything", systemImage: "magnifyingglass",
                                   description: Text("Trips, records, documents and reminders, on every car."))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.canvas)
        } else {
            let foundTrips = trips.filter { matches($0, query) }
            let foundDocuments = documents.filter { matches($0, query) }
            let foundReminders = reminders.filter { matches($0, query) }
            let foundRecords = Array(records.filter { matches($0, query) }.prefix(Self.recordLimit))
            if foundTrips.isEmpty && foundDocuments.isEmpty && foundReminders.isEmpty && foundRecords.isEmpty {
                ContentUnavailableView.search(text: query)
            } else {
                List {
                    if !foundTrips.isEmpty {
                        Section("Trips") {
                            ForEach(foundTrips) { trip in
                                NavigationLink(value: trip) { TripRow(trip: trip) }
                            }
                        }
                    }
                    if !foundDocuments.isEmpty {
                        Section("Documents") {
                            ForEach(foundDocuments, id: \.id) { document in
                                NavigationLink(value: document) { DocumentRow(document: document) }
                            }
                        }
                    }
                    if !foundReminders.isEmpty {
                        Section("Reminders") {
                            ForEach(foundReminders) { reminder in
                                NavigationLink(value: reminder) {
                                    UpcomingRow(item: .reminder(reminder), odometer: reminder.vehicle?.odometer)
                                }
                            }
                        }
                    }
                    if !foundRecords.isEmpty {
                        Section("Records") {
                            ForEach(foundRecords, id: \.id) { record in
                                NavigationLink(value: record) {
                                    RecordRow(record: record, showsVehicle: vehicles.count > 1)
                                }
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .background(Color.canvas)
            }
        }
    }

    private func matches(_ trip: Trip, _ query: String) -> Bool {
        contains([trip.name, trip.origin, trip.destination, trip.notes], query)
    }

    private func matches(_ record: VehicleRecord, _ query: String) -> Bool {
        let fields = [
            String(localized: record.kind.title), record.notes, record.document?.displayTitle, record.trip?.title,
            record.reminder?.title, record.vehicle?.displayName,
        ]
        return contains(fields, query)
    }

    private func matches(_ document: Document, _ query: String) -> Bool {
        let fields = [
            document.displayTitle, String(localized: document.typeTitle), document.issuer, document.number, document.notes,
        ]
        return contains(fields, query)
    }

    private func matches(_ reminder: Reminder, _ query: String) -> Bool {
        contains([reminder.title, reminder.notes], query)
    }

    private func contains(_ fields: [String?], _ query: String) -> Bool {
        fields.contains { $0?.localizedCaseInsensitiveContains(query) == true }
    }
}
