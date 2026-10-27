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

    /// Enough to find a thing; Records has the whole history.
    private static let recordLimit = 50

    var body: some View {
        NavigationStack {
            results
                .navigationTitle("Search")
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
            let foundDocuments = documents.filter { matches($0, query) }
            let foundReminders = reminders.filter { matches($0, query) }
            let foundRecords = Array(records.filter { matches($0, query) }.prefix(Self.recordLimit))
            if foundDocuments.isEmpty && foundReminders.isEmpty && foundRecords.isEmpty {
                ContentUnavailableView.search(text: query)
            } else {
                List {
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
                                    if reminder.isOpen {
                                        UpcomingRow(item: .reminder(reminder))
                                    } else {
                                        DoneReminderRow(reminder: reminder)
                                    }
                                }
                            }
                        }
                    }
                    if !foundRecords.isEmpty {
                        Section("Records") {
                            ForEach(foundRecords, id: \.id) { record in
                                let row = RecordRow(record: record, showsVehicle: vehicles.count > 1)
                                // A bare reading has nothing more to open, as everywhere else.
                                if record.kind == .odometer {
                                    row
                                } else {
                                    NavigationLink(value: record) { row }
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

    private func matches(_ record: VehicleRecord, _ query: String) -> Bool {
        let fields = [
            String(localized: record.kind.title), record.notes, record.vehicle?.displayName,
        ]
        return contains(fields, query)
    }

    private func matches(_ document: Document, _ query: String) -> Bool {
        let fields = [
            document.displayTitle, String(localized: document.kind.title), document.issuer, document.number, document.notes,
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
