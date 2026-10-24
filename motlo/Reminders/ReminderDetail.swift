//
//  ReminderDetail.swift
//  motlo
//
//  One reminder in full: how long is left, when and at what reading it is due,
//  how often it comes back, and its note. Done from here, by writing down what
//  it cost or without an expense: a repeating one then moves on to its next
//  time, a one-off one is kept as done. Edited and deleted from here too.
//

import SwiftData
import SwiftUI

struct ReminderDetail: View {
    let reminder: Reminder

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var doing = false
    @State private var confirmingDelete = false
    @State private var failure: PersistenceFailure?

    var body: some View {
        List {
            Section { summary }
            details
            doneSection
            if let notes = reminder.notes {
                Section("Note") { Text(notes) }
            }
            Section {
                Button("Delete Reminder", role: .destructive) { confirmingDelete = true }
            }
        }
        .navigationTitle(Text(verbatim: reminder.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { editing = true }
            }
        }
        .sheet(isPresented: $editing) {
            if let vehicle = reminder.vehicle { ReminderEditor(vehicle: vehicle, reminder: reminder) }
        }
        .sheet(isPresented: $doing) {
            if let vehicle = reminder.vehicle { ExpenseEditor(vehicle: vehicle, expense: nil, completing: reminder) }
        }
        .confirmationDialog("Delete this reminder?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete Reminder", role: .destructive) {
                do {
                    try context.deleteAndSave(reminder)
                    dismiss()
                } catch {
                    failure = PersistenceFailure(error, action: .delete)
                }
            }
        } message: {
            Text("Expenses written down for it stay.")
        }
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

            if let completed = reminder.completedAt {
                Label("Done \(completed.formatted(date: .long, time: .omitted))", systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            } else if let remaining = UpcomingItem.reminder(reminder).remaining(odometer: reminder.vehicle?.odometer) {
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
            if let date = reminder.dueDate {
                LabeledContent("Due Date", value: date.formatted(date: .long, time: .omitted))
            }
            if let reading = reminder.dueOdometer, let unit = reminder.vehicle?.distanceUnit {
                LabeledContent("At Reading", value: unit.format(reading))
            }
            if let interval {
                LabeledContent("Repeats", value: interval)
            }
        }
    }

    /// "Every 12 months · 15.000 km".
    private var interval: String? {
        let parts = [
            reminder.repeatMonths.map { String(localized: "every \($0) months") },
            reminder.repeatDistance.flatMap { distance in
                reminder.vehicle.map { String(localized: "every \($0.distanceUnit.format(distance))") }
            },
        ]
        let text = parts.compactMap { $0 }.joined(separator: " · ")
        return text.isEmpty ? nil : text
    }

    @ViewBuilder
    private var doneSection: some View {
        if reminder.completedAt == nil {
            Section {
                Button("Mark as Done", systemImage: "checkmark.circle") { doing = true }
                Button("Done Without an Expense", systemImage: "checkmark") { completeWithoutExpense() }
            } footer: {
                if reminder.repeats {
                    Text("Write down what it cost, with its receipt; the next one is set from that day and reading.")
                } else {
                    Text("Write down what it cost, with its receipt.")
                }
            }
        } else {
            Section {
                Button("Not Done Yet", systemImage: "arrow.uturn.backward") {
                    reminder.completedAt = nil
                    save()
                }
            }
        }
    }

    /// Done with nothing to write down: it moves on, or is kept as done, all the same.
    private func completeWithoutExpense() {
        reminder.complete(odometer: reminder.vehicle?.odometer)
        save()
    }

    private func save() {
        do {
            try reminder.validate()
            try context.save()
        } catch {
            context.rollback()
            failure = PersistenceFailure(error)
        }
    }
}
