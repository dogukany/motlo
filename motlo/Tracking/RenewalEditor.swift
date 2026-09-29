//
//  RenewalEditor.swift
//  motlo
//
//  Logging one period of an obligation: the new policy, the inspection that was
//  passed, the tax that was paid. It opens already filled in from the period
//  before — a policy starts where the old one ended, the length repeats, the
//  insurer or station carries over — so renewing is usually the amount and Save.
//

import MotloData
import MotloDomain
import SwiftData
import SwiftUI

struct RenewalEditor: View {
    let obligation: Obligation
    /// nil when renewing; a renewal record when editing one.
    var record: VehicleRecord?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Distance private var unit

    @State private var start = Date.now
    @State private var end = Date.now
    @State private var amount: Decimal?
    @State private var provider = ""
    @State private var mileage: Int?
    @State private var notes = ""

    /// The period before, when there was one: what "same as before" compares with.
    @State private var previousPeriod: RenewalPeriod?
    @State private var loaded = false
    @State private var confirmingDelete = false
    @FocusState private var focus: Field?

    private enum Field { case amount, provider, mileage, notes }

    private var category: ObligationCategory { obligation.category }
    private var currency: String {
        record?.currencyCode ?? obligation.vehicle?.currencyCode ?? Vehicle.localCurrencyCode
    }

    var body: some View {
        NavigationStack {
            Form {
                amountSection
                periodSection
                detailsSection
                if record != nil {
                    Section {
                        Button("Delete Record", role: .destructive) { confirmingDelete = true }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(Text(verbatim: obligation.name))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .fontWeight(.semibold)
                        .disabled(!canSave)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focus = nil }
                }
            }
            .confirmationDialog("Delete this record?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                Button("Delete Record", role: .destructive, action: delete)
            }
            .onAppear(perform: load)
            .onChange(of: start) { _, newStart in
                // A new period keeps its length when its start moves; an old one
                // being corrected keeps the end it was given.
                guard record == nil, loaded else { return }
                end = RenewalSuggestion.end(from: newStart, for: obligation.snapshot)
            }
        }
    }

    // MARK: - Sections

    /// The one big figure on the screen.
    private var amountSection: some View {
        Section {
            VStack(spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    TextField(value: $amount, format: .number.precision(.fractionLength(0...2)),
                              prompt: Text(verbatim: "0")) { Text(category.amountLabel) }
                        .font(.system(size: 36, weight: .bold))
                        .monospacedDigit()
                        .multilineTextAlignment(.trailing)
                        .keyboardType(.decimalPad)
                        .focused($focus, equals: .amount)
                        .fixedSize()
                    Text(Money.symbol(currency))
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                Text(category.amountLabel)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .contentShape(.rect)
            .onTapGesture { focus = .amount }
        }
    }

    private var periodSection: some View {
        Section {
            if category.renewsFromPreviousEnd {
                DatePicker(selection: $start, displayedComponents: .date) { Text(category.startLabel) }
            } else {
                DatePicker(selection: $start, in: ...Date.now, displayedComponents: .date) {
                    Text(category.startLabel)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                DatePicker(selection: $end, in: start..., displayedComponents: .date) { Text(category.endLabel) }
                GaugeBar(progress: 0, status: .upcoming)
                Text(verbatim: periodCaption)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }
        } footer: {
            Text("Reminds you 30, 7 and 1 days before it ends, and on the day.")
        }
    }

    private var detailsSection: some View {
        Section {
            if let label = category.providerLabel {
                TextField(String(localized: label), text: $provider)
                    .focused($focus, equals: .provider)
            }
            if category.asksForMileage {
                FieldRow(title: "Mileage", suffix: unit.symbol) {
                    TextField("Optional", value: $mileage, format: .number)
                        .keyboardType(.numberPad)
                        .focused($focus, equals: .mileage)
                }
            }
            TextField("Notes", text: $notes, axis: .vertical)
                .lineLimit(1...5)
                .focused($focus, equals: .notes)
        }
    }

    /// "1 year · same as before", or just the length once it differs.
    private var periodCaption: String {
        guard let period = RenewalPeriod.between(start, end, calendar: .current) else { return "" }
        guard period == previousPeriod else { return period.text }
        return period.text + " · " + String(localized: "same as before")
    }

    private var canSave: Bool {
        Calendar.current.startOfDay(for: end) > Calendar.current.startOfDay(for: start)
    }

    // MARK: - Loading and saving

    private func load() {
        guard !loaded else { return }
        defer { loaded = true }
        let snapshot = obligation.snapshot
        previousPeriod = RenewalSuggestion.period(for: snapshot)
        if let record {
            start = record.date
            end = record.validUntil ?? record.date
            amount = record.amountMinor.map { Money.decimal($0, currency: currency) }
            provider = record.providerName ?? ""
            mileage = record.mileage.map { unit.value(kilometers: $0) }
            notes = record.notes ?? ""
            return
        }
        let draft = RenewalSuggestion.draft(for: snapshot, now: .now)
        start = draft.start
        end = draft.end
        provider = draft.providerName ?? ""
        if category.asksForMileage, let vehicle = obligation.vehicle {
            mileage = vehicle.odometerHistory.projected(now: .now).map { unit.value(kilometers: $0) }
        }
    }

    private func save() {
        let target = record ?? obligation.renew(from: start, until: end, in: context)
        target.date = start
        target.validUntil = end
        target.currencyCode = currency
        target.amountMinor = amount.map { Money.minor($0, currency: currency) }
        target.providerName = category.providerLabel == nil ? nil : provider.trimmed.nilIfEmpty
        target.notes = notes.trimmed.nilIfEmpty
        target.setMileage(category.asksForMileage ? mileage.map { unit.kilometers(from: $0) } : nil, in: context)
        target.enforceKindRules()
        dismiss()
    }

    private func delete() {
        if let record { context.delete(record) }
        dismiss()
    }
}
