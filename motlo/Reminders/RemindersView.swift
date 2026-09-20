//
//  RemindersView.swift
//  motlo
//
//  Everything still to come on one vehicle, and what has already been met.
//

import MotloData
import MotloDomain
import SwiftData
import SwiftUI

struct RemindersView: View {
    let vehicle: Vehicle

    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var editing: VehicleReminder?
    @State private var adding = false
    @State private var completed: UUID?

    private var unit: DistanceUnit { vehicle.distanceUnit }

    var body: some View {
        let due = vehicle.upcoming()
        let done = (vehicle.reminders ?? [])
            .filter(\.isDone)
            .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }

        List {
            Section {
                if due.isEmpty {
                    Text("Nothing coming up.").foregroundStyle(.secondary)
                }
                ForEach(due) { upcoming in
                    row(upcoming)
                }
            }
            if !done.isEmpty {
                Section("Done") {
                    ForEach(done) { reminder in
                        doneRow(reminder)
                    }
                }
            }
        }
        .animation(reduceMotion ? nil : .default, value: due.map(\.id))
        .navigationTitle("Reminders")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Add Reminder", systemImage: "plus") { adding = true }
            }
        }
        .sheet(isPresented: $adding) { ReminderEditor(vehicle: vehicle) }
        .sheet(item: $editing) { ReminderEditor(vehicle: vehicle, reminder: $0) }
        .sensoryFeedback(.success, trigger: completed)
    }

    private func row(_ upcoming: Upcoming) -> some View {
        Button {
            editing = upcoming.reminder
        } label: {
            ReminderRow(due: upcoming.due, unit: unit).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .leading) {
            Button("Done", systemImage: "checkmark") {
                upcoming.reminder.complete(mileage: vehicle.latestMileage)
                completed = upcoming.reminder.id
            }
            .tint(.green)
        }
        .swipeActions(edge: .trailing) {
            Button("Delete", systemImage: "trash", role: .destructive) {
                context.delete(upcoming.reminder)
            }
        }
    }

    private func doneRow(_ reminder: VehicleReminder) -> some View {
        Button {
            editing = reminder
        } label: {
            HStack(spacing: 12) {
                RowIcon(systemName: "checkmark")
                VStack(alignment: .leading, spacing: 2) {
                    Text(reminder.snapshot.displayTitle)
                    if let completedAt = reminder.completedAt {
                        Text("Done on \(completedAt.short)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
            }
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .trailing) {
            Button("Delete", systemImage: "trash", role: .destructive) { context.delete(reminder) }
        }
    }
}
