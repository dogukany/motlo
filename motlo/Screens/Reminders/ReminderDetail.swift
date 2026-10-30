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
            Section {
                LabeledContent("Due Date", value: reminder.dueDate.formatted(date: .long, time: .omitted))
                if let months = reminder.repeatMonths {
                    LabeledContent("Repeats", value: String(localized: "every \(months) months"))
                }
                if reminder.isOpen, let last = reminder.completedAt {
                    LabeledContent("Last Done", value: last.formatted(date: .long, time: .omitted))
                }
            }
            completeSection
            if let notes = reminder.notes {
                Section("Note") { Text(notes) }
            }
            Section {
                Button("Delete Reminder", role: .destructive) { deleting = reminder }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.canvas)
        .navigationTitle(Text(verbatim: reminder.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { router.sheet = .editingReminder(reminder) }
            }
        }
        .confirmsDelete($deleting) { dismiss() }
        .persistenceAlert($failure)
    }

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

            if !reminder.isOpen, let done = reminder.completedAt {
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

    @ViewBuilder
    private var completeSection: some View {
        if reminder.isOpen {
            Section {
                CompleteButton(reminder: reminder) {
                    Label("Complete", systemImage: "checkmark.circle")
                }
            } footer: {
                if let months = reminder.repeatMonths, reminder.repeats {
                    Text("Moves it on to its next due date, \(months) months later.")
                } else {
                    Text("Marks it as done.")
                }
            }
        } else if !isLocked {
            Section {
                Button("Not Done Yet", systemImage: "arrow.uturn.backward", action: reopen)
            } footer: {
                Text("Opens it again.")
            }
        }
    }

    /// The free plan keeps this vehicle read-only.
    private var isLocked: Bool {
        reminder.vehicle.map { vehicles.isLocked($0, isPro: pro.isPro) } ?? false
    }

    /// Opening it again counts towards the free plan's open reminders, as adding one does.
    private func reopen() {
        guard FreePlan.canAddReminder(toOpen: vehicles.openReminderCount, isPro: pro.isPro) else {
            router.sheet = .pro
            return
        }
        reminder.reopen()
        do {
            try context.saveOrRollback()
            Haptics.success()
        } catch {
            failure = PersistenceFailure(error)
        }
    }
}
