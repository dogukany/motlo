import SwiftData
import SwiftUI

struct ReminderDetail: View {
    let reminder: Reminder

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppRouter.self) private var router
    @Environment(ProStore.self) private var pro
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @State private var deleting: Reminder?
    @State private var failure: PersistenceFailure?

    var body: some View {
        List {
            Section { summary }
            details
            completeSection
            if let notes = reminder.notes {
                Section("Note") { Text(notes) }
            }
            if !records.isEmpty {
                Section("Records") {
                    ForEach(records, id: \.id) { record in
                        NavigationLink(value: record) { RecordRow(record: record) }
                    }
                }
            }
            Section {
                Button("Delete Reminder", role: .destructive) { deleting = reminder }
            }
        }
        .navigationTitle(Text(verbatim: reminder.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { router.sheet = .editingReminder(reminder) }
            }
        }
        .confirmsDelete($deleting, title: Text("Delete this reminder?"),
                        message: Text("Records written down for it stay."),
                        button: Text("Delete Reminder")) { dismiss() }
        .persistenceAlert($failure)
    }

    /// Its kind, its name, and how long is left, or when it was done.
    private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            // The kind is the title until the owner names it.
            Group {
                if reminder.name?.nonEmpty != nil {
                    Label {
                        Text(reminder.kind.title)
                    } icon: {
                        Image(systemName: reminder.kind.systemImage)
                    }
                } else {
                    Image(systemName: reminder.kind.systemImage)
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

            Text(verbatim: reminder.title)
                .font(.title2.weight(.semibold))

            if !reminder.isOpen, let done = reminder.lastCompletedAt {
                Label("Done \(done.formatted(date: .long, time: .omitted))", systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            } else if let remaining = UpcomingItem.reminder(reminder).remaining {
                Label {
                    Text(verbatim: remaining.text)
                } icon: {
                    Image(systemName: "bell.fill")
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(remaining.status.style)
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }

    private var details: some View {
        Section {
            LabeledContent("Due Date", value: reminder.dueDate.formatted(date: .long, time: .omitted))
            if let months = reminder.repeatMonths {
                LabeledContent("Repeats", value: String(localized: "every \(months) months"))
            }
            if reminder.isOpen, let last = reminder.lastCompletedAt {
                LabeledContent("Last Done", value: last.formatted(date: .long, time: .omitted))
            }
        }
    }

    /// The records that completed it, newest first.
    private var records: [VehicleRecord] {
        (reminder.completionRecords ?? []).sorted { ($0.date, $0.createdAt) > ($1.date, $1.createdAt) }
    }

    @ViewBuilder
    private var completeSection: some View {
        if reminder.isOpen {
            Section {
                Button("Complete", systemImage: "checkmark.circle") { router.sheet = .completing(reminder) }
            } footer: {
                if reminder.repeats {
                    Text("""
                        Writes down what was done, with its cost and receipt if you have them, \
                        and when it's next due.
                        """)
                } else {
                    Text("Writes down what was done, with its cost and receipt if you have them.")
                }
            }
        } else if !isLocked {
            Section {
                Button("Not Done Yet", systemImage: "arrow.uturn.backward", action: reopen)
            } footer: {
                Text("Opens it again. Its record stays, no longer counted as doing it.")
            }
        }
    }

    /// A vehicle the free plan keeps read-only: its reminder is only looked at.
    private var isLocked: Bool {
        reminder.vehicle.map { vehicles.isLocked($0, isPro: pro.isPro) } ?? false
    }

    private func reopen() {
        reminder.reopen()
        do {
            try context.saveOrRollback()
        } catch {
            failure = PersistenceFailure(error)
        }
    }
}
