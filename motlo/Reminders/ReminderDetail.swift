//
//  ReminderDetail.swift
//  motlo
//
//  One reminder in full: how long is left, when and at what reading it is due,
//  how often it comes back, when it was last done, its note, and the records
//  that completed it. Completed from here, always by writing down a record
//  (what it cost is optional): a repeating one then moves on to its next
//  time, a one-off one is closed. Edited and deleted from here too.
//

import SwiftData
import SwiftUI

struct ReminderDetail: View {
    let reminder: Reminder

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var completing = false
    @State private var confirmingDelete = false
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
                        NavigationLink { RecordDetail(record: record) } label: { RecordRow(record: record) }
                    }
                }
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
        .sheet(isPresented: $completing) {
            if let vehicle = reminder.vehicle { RecordEditor(vehicle: vehicle, completing: reminder) }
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
            Text("Records written down for it stay.")
        }
        .persistenceAlert($failure)
    }

    /// Its kind, its name, and how long is left, or when it was closed.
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

            if let closed = reminder.closedAt {
                Label("Done \(closed.formatted(date: .long, time: .omitted))", systemImage: "checkmark.circle.fill")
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
            if reminder.isOpen, let last = reminder.lastCompletedAt {
                LabeledContent("Last Done", value: last.formatted(date: .long, time: .omitted))
            }
        }
    }

    /// The records that completed it, newest first.
    private var records: [VehicleRecord] {
        (reminder.completionRecords ?? []).sorted { ($0.date, $0.createdAt) > ($1.date, $1.createdAt) }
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
    private var completeSection: some View {
        if reminder.isOpen {
            Section {
                Button("Complete", systemImage: "checkmark.circle") { completing = true }
            } footer: {
                if reminder.repeats && reminder.keepsCalendar {
                    Text("""
                        Writes down what was paid, with its receipt if you have it; \
                        the next one is set from its due date, however early it's paid.
                        """)
                } else if reminder.repeats {
                    Text("""
                        Writes down what was done, with its cost and receipt if you have them; \
                        the next one is set from that day and reading.
                        """)
                } else {
                    Text("Writes down what was done, with its cost and receipt if you have them.")
                }
            }
        } else {
            Section {
                Button("Not Done Yet", systemImage: "arrow.uturn.backward", action: reopen)
            } footer: {
                Text("Opens it again. What was written down stays in the records.")
            }
        }
    }

    private func reopen() {
        reminder.closedAt = nil
        do {
            try reminder.validate()
            try context.save()
        } catch {
            context.rollback()
            failure = PersistenceFailure(error)
        }
    }
}
