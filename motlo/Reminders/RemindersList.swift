//
//  RemindersList.swift
//  motlo
//
//  Everything coming up for a car: its open reminders, nearest first, its
//  current insurance policies, and the reminders done. The Garage shows only what needs
//  attention; this is the way to the rest.
//

import SwiftUI

struct RemindersList: View {
    let vehicle: Vehicle

    var body: some View {
        let open = vehicle.upcoming.compactMap { item -> Reminder? in
            if case let .reminder(reminder) = item { return reminder }
            return nil
        }
        let done = (vehicle.reminders ?? [])
            .filter { $0.completedAt != nil }
            .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }

        let policies = vehicle.currentDocuments.filter { $0.kind == .insurance }

        List {
            if open.isEmpty && done.isEmpty && policies.isEmpty {
                Text("No reminders yet")
                    .foregroundStyle(Color.inkMuted)
            }
            if !open.isEmpty {
                Section {
                    ForEach(open) { reminder in
                        NavigationLink(value: reminder) {
                            UpcomingRow(item: .reminder(reminder), odometer: vehicle.odometer)
                        }
                    }
                }
            }
            if !policies.isEmpty {
                Section("Insurance") {
                    ForEach(policies, id: \.id) { policy in
                        NavigationLink(value: policy) { PeriodRow(document: policy) }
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
                                Text(verbatim: reminder.completedAt?.short ?? "")
                                    .foregroundStyle(Color.inkMuted)
                            }
                            .lineLimit(1)
                        }
                    }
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
