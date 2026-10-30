import MotloKit
import SwiftUI

struct RemindersList: View {
    let vehicle: Vehicle

    @Environment(AppRouter.self) private var router

    var body: some View {
        let upcoming = vehicle.upcoming
        let done = (vehicle.reminders ?? [])
            .filter { !$0.isOpen }
            .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }

        List {
            if !upcoming.isEmpty {
                Section {
                    ForEach(upcoming) { item in
                        NavigationLink(value: item) { UpcomingRow(item: item) }
                    }
                }
            }
            if !done.isEmpty {
                Section {
                    ForEach(done) { reminder in
                        NavigationLink(value: reminder) { DoneReminderRow(reminder: reminder) }
                    }
                } header: { SectionTitle("Done") }
            }
        }
        .screenList()
        .overlay {
            if upcoming.isEmpty && done.isEmpty {
                EmptyState(title: "Nothing coming up", systemImage: "bell",
                           detail: "Reminders for a service or a tax, and when your documents end, appear here.") {
                    Button("Add Reminder") { router.sheet = .reminder(vehicle, .maintenance) }.emptyStateAction()
                }
            }
        }
        .navigationTitle("Coming Up")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                // Only reminders here, as the documents list adds only documents.
                Menu { NewReminderButtons(vehicle: vehicle) } label: { Label("Add Reminder", systemImage: "plus") }
            }
        }
    }
}
