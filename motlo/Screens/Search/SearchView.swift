import SwiftData
import SwiftUI

struct SearchView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @Query(sort: [
        SortDescriptor(\VehicleRecord.day, order: .reverse),
        SortDescriptor(\VehicleRecord.createdAt, order: .reverse),
    ])
    private var records: [VehicleRecord]
    @Query(sort: \Document.createdAt, order: .reverse) private var documents: [Document]
    @Query(sort: \Reminder.createdAt, order: .reverse) private var reminders: [Reminder]
    @Binding var text: String

    /// Enough to find a thing; History has them all.
    private static let recordLimit = 50

    var body: some View {
        NavigationStack {
            results
                .navigationTitle("Search")
                .navigationBarTitleDisplayMode(.inline)
                .pushDestinations()
        }
    }

    @ViewBuilder
    private var results: some View {
        let query = text.trimmed
        if query.isEmpty {
            EmptyState(title: "Search everything", systemImage: "magnifyingglass",
                       detail: "Records, documents and reminders, on every car.")
        } else {
            let foundDocuments = documents.filter { $0.matches(query) }
            let foundReminders = reminders.filter { $0.matches(query) }
            let foundRecords = Array(records.filter { $0.matches(query, byVehicle: true) }.prefix(Self.recordLimit))
            if foundDocuments.isEmpty && foundReminders.isEmpty && foundRecords.isEmpty {
                ContentUnavailableView.search(text: query)
            } else {
                List {
                    if !foundDocuments.isEmpty {
                        Section {
                            ForEach(foundDocuments, id: \.id) { document in
                                NavigationLink(value: document) { DocumentRow(document: document) }
                            }
                        } header: { SectionTitle("Documents") }
                    }
                    if !foundReminders.isEmpty {
                        Section {
                            ForEach(foundReminders) { reminder in
                                NavigationLink(value: reminder) {
                                    if reminder.isOpen {
                                        UpcomingRow(item: .reminder(reminder))
                                    } else {
                                        DoneReminderRow(reminder: reminder)
                                    }
                                }
                            }
                        } header: { SectionTitle("Reminders") }
                    }
                    if !foundRecords.isEmpty {
                        Section {
                            ForEach(foundRecords, id: \.id) { record in
                                let row = RecordRow(record: record, showsVehicle: vehicles.count > 1)
                                // A bare reading has nothing more to open, as everywhere else.
                                if record.kind == .odometer {
                                    row
                                } else {
                                    NavigationLink(value: record) { row }
                                }
                            }
                        } header: { SectionTitle("Records") }
                    }
                }
                .screenList()
            }
        }
    }
}
