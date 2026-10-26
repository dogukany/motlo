import SwiftUI

struct RemindersList: View {
    let vehicle: Vehicle

    @Environment(AppRouter.self) private var router

    var body: some View {
        let upcoming = vehicle.upcoming
        let done = (vehicle.reminders ?? [])
            .filter { !$0.isOpen }
            .sorted { ($0.lastCompletedAt ?? .distantPast) > ($1.lastCompletedAt ?? .distantPast) }

        List {
            if !upcoming.isEmpty {
                Section {
                    ForEach(upcoming) { item in
                        NavigationLink(value: item) { UpcomingRow(item: item) }
                    }
                }
            }
            if !done.isEmpty {
                Section("Done") {
                    ForEach(done) { reminder in
                        NavigationLink(value: reminder) {
                            HStack(spacing: 12) {
                                RowIcon(systemName: reminder.kind.systemImage)
                                Text(verbatim: reminder.title).font(.subheadline.weight(.semibold))
                                Spacer(minLength: 8)
                                Text(verbatim: reminder.lastCompletedAt?.short ?? "")
                                    .foregroundStyle(Color.inkMuted)
                            }
                            .lineLimit(1)
                        }
                    }
                }
            }
        }
        .overlay {
            if upcoming.isEmpty && done.isEmpty {
                EmptyState(title: "Nothing coming up", systemImage: "bell",
                           detail: "Reminders for a service or a tax, and the ends of your papers, appear here.") {
                    Button("Add Reminder") { router.sheet = .reminder(vehicle, .maintenance) }.emptyStateAction()
                }
            }
        }
        .navigationTitle("Coming Up")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                AddMenu(vehicle: vehicle) { Label("Add", systemImage: "plus") }
            }
        }
    }
}
