//
//  RemindersList.swift
//  motlo
//
//  Everything coming up for a car, nearest first: the ends of its current
//  documents that come up (a policy, an inspection, a paper with a reminder)
//  and its open reminders; then the reminders done. The Garage shows only what
//  needs attention; this is the way to the rest.
//

import SwiftUI

struct RemindersList: View {
    let vehicle: Vehicle

    var body: some View {
        let upcoming = vehicle.upcoming
        let done = (vehicle.reminders ?? [])
            .filter { !$0.isOpen }
            .sorted { ($0.closedAt ?? .distantPast) > ($1.closedAt ?? .distantPast) }

        List {
            if upcoming.isEmpty && done.isEmpty {
                Text("No reminders yet")
                    .foregroundStyle(Color.inkMuted)
            }
            if !upcoming.isEmpty {
                Section {
                    ForEach(upcoming) { item in
                        switch item {
                        case let .document(document):
                            NavigationLink(value: document) { UpcomingRow(item: item, odometer: vehicle.odometer) }
                        case let .reminder(reminder):
                            NavigationLink(value: reminder) { UpcomingRow(item: item, odometer: vehicle.odometer) }
                        }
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
                                Text(verbatim: reminder.closedAt?.short ?? "")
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
