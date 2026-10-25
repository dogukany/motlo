//
//  RecordDetail.swift
//  motlo
//
//  One record in full: what it was, what it cost if that is known, when, at
//  what reading, how much fuel at what price, what was written down, the
//  document it belongs to, the reminder it completed, and its receipts.
//  Edited and deleted from here.
//

import SwiftData
import SwiftUI

struct RecordDetail: View {
    let record: VehicleRecord

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.currency) private var currency
    @Environment(AppRouter.self) private var router
    @State private var confirmingDelete = false
    @State private var failure: PersistenceFailure?

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Label {
                        Text(record.kind.title)
                    } icon: {
                        Image(systemName: record.kind.systemImage)
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                    // The cost large when it is known; otherwise what happened.
                    if let amount = record.amount {
                        Text(verbatim: Money.format(amount, currency: currency))
                            .font(.largeTitle.weight(.semibold))
                            .figure()
                    } else {
                        Text(verbatim: record.notes ?? String(localized: record.kind.title))
                            .font(.title2.weight(.semibold))
                    }
                }
                .padding(.vertical, 6)
                .accessibilityElement(children: .combine)
            }

            Section {
                LabeledContent("Date", value: record.date.formatted(date: .long, time: .omitted))
                if let reading = record.odometer, let unit = record.vehicle?.distanceUnit {
                    LabeledContent("Odometer", value: unit.format(reading))
                }
                if let document = record.document {
                    NavigationLink(value: document) {
                        LabeledContent(document.kind == .insurance ? LocalizedStringKey("Policy") : "Document") {
                            Text(verbatim: document.displayTitle)
                        }
                    }
                }
                if let reminder = record.reminder {
                    NavigationLink(value: reminder) {
                        LabeledContent("Reminder") { Text(verbatim: reminder.title) }
                    }
                }
            }

            if let quantity = record.quantity, let unit = record.quantityUnit {
                Section {
                    LabeledContent("Quantity", value: unit.format(quantity))
                    if let amount = record.amount,
                       let price = Money.unitPrice(amount: amount, quantity: quantity, unit: unit, currency: currency) {
                        LabeledContent("Unit Price", value: price)
                    }
                    LabeledContent {
                        Text(record.isFullTank ? "Yes" : "No")
                    } label: {
                        Text(unit.fullTitle)
                    }
                }
            }

            if let notes = record.notes, !notes.isEmpty, record.amount != nil {
                Section("Note") {
                    Text(notes)
                }
            }

            AttachmentsSection(attachments: record.attachments, owner: .record(record))

            Section {
                Button("Delete Record", role: .destructive) { confirmingDelete = true }
            }
        }
        .navigationTitle(Text(record.kind.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { router.sheet = .editingRecord(record) }
            }
        }
        .alert("Delete this record?", isPresented: $confirmingDelete) {
            Button("Delete Record", role: .destructive) {
                do {
                    try context.deleteAndSave(record)
                    dismiss()
                } catch {
                    failure = PersistenceFailure(error, action: .delete)
                }
            }
            Button("Cancel", role: .cancel) {}
        }
        .persistenceAlert($failure)
    }
}
