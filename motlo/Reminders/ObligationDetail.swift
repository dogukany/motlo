//
//  ObligationDetail.swift
//  motlo
//
//  One obligation in full: how long is left, who it is with, the period and the
//  number. A new period is started from here when it is renewed; it is edited
//  and deleted from here too.
//

import SwiftData
import SwiftUI

struct ObligationDetail: View {
    let obligation: Obligation

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var sheet: Sheet?
    @State private var confirmingDelete = false

    private enum Sheet: Identifiable {
        case edit, renew
        var id: Self { self }
    }

    var body: some View {
        List {
            Section { summary }

            Section {
                if let provider = obligation.provider {
                    LabeledContent { Text(verbatim: provider) } label: { Text(obligation.kind.providerLabel) }
                }
                if let start = obligation.startDate {
                    LabeledContent {
                        Text(start.formatted(date: .long, time: .omitted))
                    } label: {
                        Text(obligation.kind.startLabel)
                    }
                }
                if let end = obligation.endDate {
                    LabeledContent {
                        Text(end.formatted(date: .long, time: .omitted))
                    } label: {
                        Text(obligation.kind.endLabel)
                    }
                }
                if let reference = obligation.reference {
                    LabeledContent("Policy Number") { Text(verbatim: reference).textSelection(.enabled) }
                }
            }

            if let notes = obligation.notes {
                Section("Note") { Text(notes) }
            }

            Section {
                Button("Start a New Period", systemImage: "arrow.triangle.2.circlepath") { sheet = .renew }
            } footer: {
                Text("When it is renewed: the new period starts where this one ends.")
            }

            Section {
                Button("Delete Reminder", role: .destructive) { confirmingDelete = true }
            }
        }
        .navigationTitle(Text(verbatim: obligation.name))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { sheet = .edit }
            }
        }
        .sheet(item: $sheet) { sheet in
            if let vehicle = obligation.vehicle {
                ObligationEditor(vehicle: vehicle, obligation: obligation, mode: sheet == .edit ? .edit : .renew)
            }
        }
        .confirmationDialog("Delete this reminder?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete Reminder", role: .destructive) {
                context.delete(obligation)
                try? context.save()
                dismiss()
            }
        }
    }

    /// Its kind, and how long is left, large and in the row's colour.
    private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label {
                Text(obligation.kind.title)
            } icon: {
                Image(systemName: obligation.kind.systemImage)
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

            if let end = obligation.endDate, let days = obligation.daysLeft {
                Text(verbatim: Due.remainingText(daysLeft: days, until: end))
                    .font(.largeTitle.weight(.semibold))
                    .foregroundStyle(Due.status(daysLeft: days) == .upcoming
                                     ? AnyShapeStyle(.primary) : Due.status(daysLeft: days).style)
                    .figure()
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}
