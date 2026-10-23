//
//  ExpenseDetail.swift
//  motlo
//
//  One expense in full: what it was, what it cost, when, at what reading, what
//  was written down, the policy it pays for and its receipts. Edited from here,
//  and deleted from here.
//

import SwiftData
import SwiftUI

struct ExpenseDetail: View {
    let expense: Expense

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var confirmingDelete = false

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Label {
                        Text(expense.category.title)
                    } icon: {
                        Image(systemName: expense.category.systemImage)
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                    Text(verbatim: Money.format(expense.amountMinor, currency: expense.vehicle?.currencyCode ?? ""))
                        .font(.largeTitle.weight(.semibold))
                        .figure()
                }
                .padding(.vertical, 6)
                .accessibilityElement(children: .combine)
            }

            Section {
                LabeledContent("Date", value: expense.date.formatted(date: .long, time: .omitted))
                if let reading = expense.odometer {
                    LabeledContent("Odometer", value: Distance.format(reading))
                }
                if let policy = expense.policy {
                    NavigationLink {
                        PolicyDetail(policy: policy)
                    } label: {
                        LabeledContent("Policy") { Text(verbatim: policy.title) }
                    }
                }
            }

            if let notes = expense.notes, !notes.isEmpty {
                Section("Note") {
                    Text(notes)
                }
            }

            AttachmentsSection(attachments: expense.attachments) { $0.expense = expense }

            Section {
                Button("Delete Expense", role: .destructive) { confirmingDelete = true }
            }
        }
        .navigationTitle(Text(expense.category.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { editing = true }
            }
        }
        .sheet(isPresented: $editing) {
            if let vehicle = expense.vehicle { ExpenseEditor(vehicle: vehicle, expense: expense) }
        }
        .confirmationDialog("Delete this expense?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete Expense", role: .destructive) {
                context.delete(expense)
                try? context.save()
                dismiss()
            }
        }
    }
}
