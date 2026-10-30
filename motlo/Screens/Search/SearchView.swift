import MotloKit
import SwiftUI

/// The car picked in the Garage, as History and Documents show it.
struct SearchView: View {
    @Binding var text: String

    var body: some View {
        VehicleTab(emptyDetail: "Add your car, then find anything written down for it.") { vehicle in
            SearchResults(vehicle: vehicle, query: text.trimmed)
                .navigationTitle("Search")
                .navigationBarTitleDisplayMode(.inline)
                .pushDestinations()
        }
    }
}

private struct SearchResults: View {
    let vehicle: Vehicle
    let query: String

    /// Enough to find a thing; History has them all.
    private static let recordLimit = 50

    var body: some View {
        if query.isEmpty {
            EmptyState(title: "Search everything", systemImage: "magnifyingglass",
                       detail: "Records, documents and reminders of this car.")
        } else {
            let documents = vehicle.sortedDocuments.filter { $0.matches(query) }
            let reminders = (vehicle.reminders ?? []).sorted { $0.createdAt > $1.createdAt }.filter { $0.matches(query) }
            let records = Array(vehicle.sortedRecords.filter { $0.matches(query) }.prefix(Self.recordLimit))
            if documents.isEmpty && reminders.isEmpty && records.isEmpty {
                ContentUnavailableView.search(text: query)
            } else {
                List {
                    if !documents.isEmpty {
                        Section {
                            ForEach(documents, id: \.id) { document in
                                NavigationLink(value: document) { DocumentRow(document: document) }
                            }
                        } header: { SectionTitle("Documents") }
                    }
                    if !reminders.isEmpty {
                        Section {
                            ForEach(reminders, id: \.id) { reminder in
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
                    if !records.isEmpty {
                        Section {
                            ForEach(records, id: \.id) { record in
                                // A bare reading has nothing more to open, as everywhere else.
                                if record.kind == .odometer {
                                    RecordRow(record: record)
                                } else {
                                    NavigationLink(value: record) { RecordRow(record: record) }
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
