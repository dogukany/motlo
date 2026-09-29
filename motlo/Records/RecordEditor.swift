//
//  RecordEditor.swift
//  motlo
//
//  Logging a service, a repair or an expense. They are one kind of thing — a
//  VehicleRecord — and differ only in what each asks for, gathered under "What
//  each kind asks for" rather than scattered through the form. Renewals have a
//  form of their own, RenewalEditor.
//

import MotloData
import MotloDomain
import SwiftData
import SwiftUI

struct RecordEditor: View {
    let vehicle: Vehicle
    let kind: RecordKind
    /// nil when adding.
    var record: VehicleRecord?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Distance private var unit

    // What happened, and when.
    @State private var date = Date.now
    @State private var category = ExpenseCategory.parking

    // What it involved.
    @State private var mileage: Int?
    @State private var amount: Decimal?
    @State private var provider = ""
    @State private var notes = ""

    // The sheet itself, not part of the record.
    @State private var loaded = false
    @State private var confirmingDelete = false
    @FocusState private var focus: Field?

    private enum Field { case mileage, amount, provider, notes }

    /// Amounts are entered in the currency the record already has, or the one
    /// the vehicle spends in.
    private var currency: String { record?.currencyCode ?? vehicle.currencyCode }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            Form {
                whenSection
                detailsSection
                notesSection
                if record != nil { deleteSection }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(Text(kind.title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(!canSave)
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
        }
    }

    // MARK: - What each kind asks for
    //
    // Four short answers, kept side by side: reading them together tells you the
    // whole shape of each kind without hunting through the form.

    /// Mileage belongs to whatever was read off the car, not off a piece of paper.
    private var showsMileage: Bool {
        kind == .maintenance || kind == .repair
    }

    /// What the money is called for this kind.
    private var amountLabel: LocalizedStringKey {
        kind == .expense ? "Amount" : "Cost"
    }

    /// Who was paid, when there is someone worth naming.
    private var providerPrompt: LocalizedStringResource? {
        switch kind {
        case .maintenance, .repair: "Workshop"
        case .expense: "Place"
        case .renewal: nil
        }
    }

    /// An expense is only its money, so it needs the money.
    private var canSave: Bool {
        !kind.needsAmount || (amount ?? 0) > 0
    }

    // MARK: - When

    /// When it happened, and for an expense what it was.
    private var whenSection: some View {
        Section {
            if kind == .expense {
                Picker("Category", selection: $category) {
                    ForEach(ExpenseCategory.allCases, id: \.self) { Text($0.title).tag($0) }
                }
            }
            DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
        }
    }

    // MARK: - Details

    private var detailsSection: some View {
        Section {
            if showsMileage {
                FieldRow(title: "Mileage", suffix: unit.symbol) {
                    TextField("Optional", value: $mileage, format: .number)
                        .keyboardType(.numberPad)
                        .focused($focus, equals: .mileage)
                }
            }
            FieldRow(title: amountLabel, suffix: Money.symbol(currency)) {
                TextField(kind.needsAmount ? "Required" : "Optional", value: $amount,
                          format: .number.precision(.fractionLength(0...2)))
                    .keyboardType(.decimalPad)
                    .focused($focus, equals: .amount)
            }
            if let providerPrompt {
                TextField(String(localized: providerPrompt), text: $provider)
                    .focused($focus, equals: .provider)
            }
        }
    }

    // MARK: - Notes and deleting

    private var notesSection: some View {
        Section {
            TextField("Notes", text: $notes, axis: .vertical)
                .lineLimit(1...5)
                .focused($focus, equals: .notes)
        }
    }

    private var deleteSection: some View {
        Section {
            Button("Delete Record", role: .destructive) { confirmingDelete = true }
        }
    }

    // MARK: - Loading

    private func load() {
        guard !loaded else { return }
        loaded = true
        guard let record else { return prefill() }
        date = record.date
        category = record.expenseCategory ?? .parking
        mileage = record.mileage.map { unit.value(kilometers: $0) }
        amount = record.amountMinor.map { Money.decimal($0, currency: currency) }
        provider = record.providerName ?? ""
        notes = record.notes ?? ""
    }

    /// Sensible starting values; the owner corrects them.
    private func prefill() {
        if showsMileage { mileage = vehicle.odometerHistory.projected(now: .now).map { unit.value(kilometers: $0) } }
    }

    // MARK: - Saving

    private func save() {
        let target = record ?? VehicleRecord(kindRaw: kind.rawValue, date: date, vehicle: vehicle)
        if record == nil { context.insert(target) }
        target.date = date
        target.kind = kind
        target.currencyCode = currency
        target.expenseCategory = category
        target.amountMinor = amount.map { Money.minor($0, currency: currency) }
        target.providerName = provider.trimmed.nilIfEmpty
        target.notes = notes.trimmed.nilIfEmpty
        target.setMileage(showsMileage ? mileage.map { unit.kilometers(from: $0) } : nil, in: context)
        // Whatever this kind does not carry is cleared, so a record never keeps a
        // value from a kind it is not.
        target.enforceKindRules()
        dismiss()
    }

    private func delete() {
        if let record { context.delete(record) }
        dismiss()
    }
}
