import MotloKit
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
                Section { Text(notes) } header: { SectionTitle("Note") }
            }
            Section {
                Button("Delete Reminder", role: .destructive) { deleting = reminder }
            }
        }
        .screenList()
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
        DetailSummary(item: .reminder(reminder)) {
            if !reminder.isOpen, let done = reminder.completedAt {
                Label("Done \(done.formatted(date: .long, time: .omitted))", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(Color.inkMuted)
            } else {
                RemainingLabel(end: reminder.dueDate)
            }
        }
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
        } else if !vehicles.isLocked(reminder.vehicle, isPro: pro.isPro) {
            Section {
                Button("Not Done Yet", systemImage: "arrow.uturn.backward", action: reopen)
            } footer: {
                Text("Opens it again.")
            }
        }
    }

    /// Opening it again counts towards the free plan's open reminders, as adding one does.
    private func reopen() {
        guard vehicles.canOpenReminder(isPro: pro.isPro) else {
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
