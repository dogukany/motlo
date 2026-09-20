//
//  RecordDetailView.swift
//  motlo
//
//  One record in full: what it was, when, at what mileage, what it cost and
//  whatever was scanned with it.
//

import MotloData
import MotloDomain
import QuickLook
import SwiftData
import SwiftUI

struct RecordDetailView: View {
    let record: VehicleRecord

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var preview: URL?
    @State private var confirmingDelete = false

    private var unit: DistanceUnit { record.vehicle?.distanceUnit ?? .kilometers }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Label {
                        Text(record.title)
                    } icon: {
                        Image(systemName: record.kind.symbol)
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
                LabeledContent(dateLabel, value: record.date.long)
                if record.kind.isObligation, let end = record.validUntil {
                    LabeledContent(endLabel, value: end.long)
                }
                if let mileage = record.mileage {
                    LabeledContent("Mileage", value: unit.format(mileage))
                }
                if let quantity = record.quantity, record.kind == .fuel {
                    let fuelUnit = String(localized: (record.vehicle?.fuel ?? .petrol).quantityUnit)
                    LabeledContent("Quantity",
                                   value: "\(quantity.formatted(.number.precision(.fractionLength(0...2)))) \(fuelUnit)")
                    LabeledContent("Filled the tank", value: record.isFullTank ? String(localized: "Yes") : String(localized: "No"))
                }
                if let provider = record.providerName, !provider.isEmpty {
                    LabeledContent(providerLabel, value: provider)
                }
            }

            if let notes = record.notes, !notes.isEmpty {
                Section("Notes") {
                    Text(notes)
                }
            }

            let documents = (record.documents ?? []).sorted { $0.createdAt < $1.createdAt }
            if !documents.isEmpty {
                Section("Documents") {
                    ForEach(documents) { document in
                        Button { preview = document.previewURL() } label: {
                            DocumentRow(title: document.displayTitle, data: document.data, isPDF: document.isPDF)
                        }
                        .foregroundStyle(.primary)
                    }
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
            if let vehicle = record.vehicle {
                RecordEditor(vehicle: vehicle, kind: record.kind, record: record)
            }
        }
        .confirmationDialog("Delete this record?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete Record", role: .destructive) {
                context.delete(record)
                dismiss()
            }
        }
        .quickLookPreview($preview)
    }

    private var dateLabel: LocalizedStringKey {
        switch record.kind {
        case .insurance: "Starts"
        case .inspection: "Inspected on"
        case .tax: "Paid on"
        default: "Date"
        }
    }

    private var endLabel: LocalizedStringKey {
        switch record.kind {
        case .insurance: "Ends"
        case .inspection: "Valid until"
        default: "Next payment"
        }
    }

    private var providerLabel: LocalizedStringKey {
        switch record.kind {
        case .insurance: "Insurer"
        case .inspection, .fuel: "Station"
        case .maintenance, .repair: "Workshop"
        default: "Place"
        }
    }
}
