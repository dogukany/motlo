//
//  RecordForm.swift
//  motlo
//
//  Adding a record. Each kind shows only its own fields and is saved through its
//  factory. Dates are the owner's; the form only proposes the period of the
//  previous record of the same kind.
//

import MotloData
import MotloDomain
import SwiftUI

struct RecordForm: View {
    let vehicle: Vehicle
    let kind: RecordKind

    @Environment(\.dismiss) private var dismiss

    @State private var coverage: InsuranceCoverage
    @State private var maintenanceItems: Set<MaintenanceItem>
    @State private var category = ExpenseCategory.fuel
    @State private var date = Date.now
    @State private var nextDueDate = Date.now
    @State private var mileage: Int?
    @State private var amount: Decimal?
    @State private var provider = ""
    @State private var notes = ""
    @FocusState private var focus: Field?

    private enum Field { case mileage, amount, provider, notes }

    init(vehicle: Vehicle, kind: RecordKind, coverage: InsuranceCoverage? = nil, item: MaintenanceItem? = nil) {
        self.vehicle = vehicle
        self.kind = kind
        _coverage = State(initialValue: coverage ?? .liability)
        _maintenanceItems = State(initialValue: item.map { [$0] } ?? [])
    }

    var body: some View {
        NavigationStack {
            Form {
                kindSection
                detailsSection
                Section {
                    TextField("Notes", text: $notes, axis: .vertical)
                        .focused($focus, equals: .notes)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(Text(kind.title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(!canSave)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focus = nil }
                }
            }
            .onAppear(perform: prefill)
        }
    }

    // MARK: - Sections

    @ViewBuilder
    private var kindSection: some View {
        switch kind {
        case .insurance:
            Section {
                Picker("Type", selection: $coverage) {
                    ForEach(InsuranceCoverage.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                DatePicker("Starts", selection: startDate, displayedComponents: .date)
                DatePicker("Ends", selection: $nextDueDate, in: date..., displayedComponents: .date)
            }
        case .inspection:
            Section {
                DatePicker("Inspected on", selection: startDate, in: ...Date.now, displayedComponents: .date)
                DatePicker("Valid until", selection: $nextDueDate, in: date..., displayedComponents: .date)
            }
        case .tax:
            Section {
                DatePicker("Paid on", selection: startDate, in: ...Date.now, displayedComponents: .date)
                DatePicker("Next payment", selection: $nextDueDate, in: date..., displayedComponents: .date)
            } footer: {
                Text("motlo reminds you before the next payment.")
            }
        case .maintenance:
            Section {
                DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
                NavigationLink {
                    MaintenanceItemPicker(selection: $maintenanceItems)
                } label: {
                    LabeledContent("Work done", value: itemsSummary)
                }
            } footer: {
                Text("Each item's next service follows from its usual interval.")
            }
        case .expense:
            Section {
                Picker("Category", selection: $category) {
                    ForEach(ExpenseCategory.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
            }
        case .repair, .other:
            Section {
                DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
            }
        }
    }

    private var detailsSection: some View {
        Section {
            if kind != .insurance && kind != .tax {
                HStack {
                    TextField("Mileage", value: $mileage, format: .number)
                        .keyboardType(.numberPad)
                        .focused($focus, equals: .mileage)
                    Text(vehicle.distanceUnit.symbol).foregroundStyle(.secondary)
                }
            }
            HStack {
                TextField(kind == .insurance ? "Premium" : "Amount", value: $amount, format: .number.precision(.fractionLength(0...2)))
                    .keyboardType(.decimalPad)
                    .focused($focus, equals: .amount)
                Text(Money.symbol(vehicle.country.currencyCode)).foregroundStyle(.secondary)
            }
            if let providerPrompt {
                TextField(providerPrompt, text: $provider)
                    .focused($focus, equals: .provider)
            }
        }
    }

    private var providerPrompt: LocalizedStringKey? {
        switch kind {
        case .insurance: "Insurer"
        case .inspection: "Station"
        case .maintenance, .repair: "Workshop"
        case .expense: "Place"
        case .tax, .other: nil
        }
    }

    private var itemsSummary: String {
        MaintenanceItem.allCases.filter(maintenanceItems.contains)
            .map { String(localized: $0.title) }
            .joined(separator: ", ")
    }

    /// Moving the start keeps the period, so a policy's end follows its start.
    private var startDate: Binding<Date> {
        Binding {
            date
        } set: { newValue in
            let days = Calendar.current.dateComponents([.day], from: date, to: newValue).day ?? 0
            nextDueDate = Calendar.current.date(byAdding: .day, value: days, to: nextDueDate) ?? nextDueDate
            date = newValue
        }
    }

    // MARK: - Saving

    private var canSave: Bool {
        switch kind {
        case .insurance, .inspection, .tax: nextDueDate > date
        case .maintenance: !maintenanceItems.isEmpty
        case .expense: (amount ?? 0) > 0
        case .repair, .other: true
        }
    }

    /// Starts from the previous record of the same kind: a renewed policy begins where
    /// the old one ended, and the next date keeps the owner's own period.
    private func prefill() {
        let calendar = Calendar.current
        let previous = (vehicle.records ?? [])
            .filter { $0.kind == kind && (kind != .insurance || $0.coverage == coverage) }
            .max { $0.date < $1.date }
        if kind == .insurance, let end = previous?.nextDueDate { date = end }
        let previousMonths = previous.flatMap { record in
            record.nextDueDate.flatMap { calendar.dateComponents([.month], from: record.date, to: $0).month }
        }
        let months = previousMonths.flatMap { $0 > 0 ? $0 : nil } ?? (kind == .inspection ? 24 : 12)
        nextDueDate = calendar.date(byAdding: .month, value: months, to: date) ?? date
        if kind == .maintenance || kind == .repair { mileage = vehicle.estimatedOdometer() }
    }

    private func save() {
        let currency = vehicle.country.currencyCode
        let minor = amount.map { Money.minor(from: $0, currency: currency) }
        let record: VehicleRecord = switch kind {
        case .insurance: .insurance(coverage, from: date, until: nextDueDate, vehicle: vehicle)
        case .inspection: .inspection(on: date, validUntil: nextDueDate, vehicle: vehicle)
        case .tax: .tax(paidOn: date, nextDueDate: nextDueDate, vehicle: vehicle)
        case .maintenance:
            .maintenance(MaintenanceItem.allCases.filter(maintenanceItems.contains), on: date, mileage: mileage, vehicle: vehicle)
        case .expense: .expense(category, amountMinor: minor ?? 0, on: date, vehicle: vehicle)
        case .repair, .other: .repair(on: date, vehicle: vehicle)
        }
        record.mileage = mileage
        record.amountMinor = minor
        record.providerName = provider.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : provider
        record.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : notes
        dismiss()
    }
}

private struct MaintenanceItemPicker: View {
    @Binding var selection: Set<MaintenanceItem>

    var body: some View {
        List(MaintenanceItem.allCases, id: \.self) { item in
            Button {
                if selection.contains(item) { selection.remove(item) } else { selection.insert(item) }
            } label: {
                HStack {
                    Text(item.title)
                    Spacer()
                    if selection.contains(item) {
                        Image(systemName: "checkmark").foregroundStyle(.tint)
                    }
                }
            }
            .foregroundStyle(.primary)
        }
        .navigationTitle("Work done")
        .navigationBarTitleDisplayMode(.inline)
    }
}
