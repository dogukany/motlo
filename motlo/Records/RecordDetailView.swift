//
//  RecordDetailView.swift
//  motlo
//
//  One record in full: what it was, when, at what mileage and what it cost.
//

import MotloData
import MotloDomain
import SwiftData
import SwiftUI

struct RecordDetailView: View {
    let record: VehicleRecord

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var confirmingDelete = false

    @Distance private var unit

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Label {
                        Text(record.title)
                    } icon: {
                        Image(systemName: record.symbol)
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                    if let amount = record.amountMinor, let currency = record.currencyCode {
                        Text(Money.format(amount, currency: currency, showsFraction: true))
                            .font(.largeTitle.weight(.semibold))
                            .figure()
                    } else {
                        Text(record.date.long)
                            .font(.title2.weight(.semibold))
                    }
                }
                .padding(.vertical, 6)
                .accessibilityElement(children: .combine)
            }

            Section {
                LabeledContent { Text(record.date.long) } label: { Text(dateLabel) }
                if record.kind == .renewal, let end = record.validUntil {
                    LabeledContent { Text(end.long) } label: { Text(endLabel) }
                }
                if let mileage = record.mileage {
                    LabeledContent("Mileage", value: unit.format(mileage))
                }
                if let provider = record.providerName, !provider.isEmpty {
                    LabeledContent { Text(provider) } label: { Text(providerLabel) }
                }
            }

            if let notes = record.notes, !notes.isEmpty {
                Section("Notes") {
                    Text(notes)
                }
            }

            Section {
                Button("Delete Record", role: .destructive) { confirmingDelete = true }
            }
        }
        .navigationTitle(record.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { editing = true }
            }
        }
        .sheet(isPresented: $editing) {
            if record.kind == .renewal, let obligation = record.obligation {
                RenewalEditor(obligation: obligation, record: record)
            } else if let vehicle = record.vehicle {
                RecordEditor(vehicle: vehicle, kind: record.kind, record: record)
            }
        }
        .confirmationDialog("Delete this record?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete Record", role: .destructive) {
                context.delete(record)
                dismiss()
            }
        }
    }

    /// A renewal's labels come from its obligation; everything else has a date
    /// and, for a service, a workshop.
    private var category: ObligationCategory? {
        record.kind == .renewal ? record.obligation?.category ?? .other : nil
    }

    private var dateLabel: LocalizedStringResource { category?.startLabel ?? "Date" }

    private var endLabel: LocalizedStringResource { category?.endLabel ?? "Ends" }

    private var providerLabel: LocalizedStringResource {
        if let category { return category.providerLabel ?? "Place" }
        return record.kind == .expense ? "Place" : "Workshop"
    }
}
