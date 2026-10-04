//
//  ExpenseEditor.swift
//  motlo
//
//  Adds an expense or edits one. The amount comes first and the keyboard opens
//  with it; the category is one tap, defaulting to whatever this vehicle was
//  last spent on. A reading entered here moves the vehicle's odometer forward.
//

import SwiftData
import SwiftUI

struct ExpenseEditor: View {
    let expense: Expense?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(PremiumStore.self) private var premium
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @State private var vehicle: Vehicle
    @State private var amount: Decimal?
    @State private var category: ExpenseCategory
    @State private var date = Date.now
    @State private var odometer: Int?
    @State private var notes = ""
    @State private var receipt: Data?
    @State private var receiptPreparing = false
    @State private var saveFailed = false
    @FocusState private var amountFocused: Bool

    init(vehicle: Vehicle, expense: Expense?) {
        self.expense = expense
        _vehicle = State(initialValue: expense?.vehicle ?? vehicle)
        _category = State(initialValue: expense?.category ?? vehicle.sortedExpenses.first?.category ?? .fuel)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    amountField
                    if expense == nil && choices.count > 1 { vehiclePicker }
                }
                .listRowBackground(Color.clear)

                Section {
                    categoryGrid
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))

                Section {
                    DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
                    FieldRow(title: "Odometer", suffix: Distance.symbol) {
                        TextField("Odometer", value: $odometer, format: .number.grouping(.never),
                                  prompt: Text(vehicle.odometer.map { $0.formatted() } ?? "0"))
                            .keyboardType(.numberPad)
                    }
                    TextField("Note", text: $notes, prompt: Text("Station, workshop, anything"), axis: .vertical)
                        .lineLimit(1...4)
                }

                Section {
                    ReceiptField(data: $receipt, isPreparing: $receiptPreparing)
                }

                if let expense {
                    Section {
                        Button("Delete Expense", role: .destructive) {
                            context.delete(expense)
                            try? context.save()
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(expense == nil ? "New Expense" : "Edit Expense")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(minorAmount <= 0 || receiptPreparing)
                }
            }
            .alert("Couldn't save", isPresented: $saveFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Please try again.")
            }
            .onAppear(perform: load)
        }
    }

    // MARK: - Fields

    private var amountField: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(verbatim: Money.symbol(vehicle.currencyCode))
                .font(.system(size: 30, weight: .semibold, design: .rounded))
                .foregroundStyle(.tertiary)
            // No grouping: "1.640" would read back as 1,64 in locales that group with a dot.
            TextField("Amount", value: $amount, format: amountFormat, prompt: Text(verbatim: "0"))
                .font(.system(size: 44, weight: .bold, design: .rounded))
                .monospacedDigit()
                .keyboardType(.decimalPad)
                .focused($amountFocused)
                .fixedSize()
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }

    private var amountFormat: Decimal.FormatStyle {
        .number.grouping(.never).precision(.fractionLength(0...MinorUnits.fractionDigits(currency: vehicle.currencyCode)))
    }

    private var vehiclePicker: some View {
        Picker("Vehicle", selection: $vehicle) {
            ForEach(choices) { Text($0.displayName).tag($0) }
        }
        .pickerStyle(.menu)
        .frame(maxWidth: .infinity)
    }

    private var categoryGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
            ForEach(ExpenseCategory.allCases, id: \.self) { option in
                Button { category = option } label: {
                    VStack(spacing: 5) {
                        Image(systemName: option.systemImage)
                            .font(.system(size: 17, weight: .medium))
                            .frame(height: 22)
                        Text(option.title).font(.caption2.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .foregroundStyle(category == option ? Color(.systemBackground) : .primary)
                    .background(category == option ? Color.primary : Color(.secondarySystemGroupedBackground),
                                in: .rect(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(category == option ? .isSelected : [])
            }
        }
    }

    /// Vehicles an expense can go on: those the plan lets change.
    private var choices: [Vehicle] {
        vehicles.filter { !vehicles.isLocked($0, isPro: premium.isPro) }
    }

    private var minorAmount: Int {
        amount.map { Money.minor($0, currency: vehicle.currencyCode) } ?? 0
    }

    // MARK: - Load and save

    private func load() {
        guard let expense else {
            amountFocused = true
            return
        }
        amount = Money.decimal(expense.amountMinor, currency: vehicle.currencyCode)
        date = expense.date
        odometer = expense.odometer
        notes = expense.notes ?? ""
        receipt = expense.receipt
    }

    private func save() {
        let target = expense ?? Expense(vehicle: vehicle)
        if expense == nil { context.insert(target) }
        target.category = category
        target.amountMinor = minorAmount
        target.date = date
        target.odometer = odometer.flatMap { $0 > 0 ? $0 : nil }
        target.notes = notes.nonEmpty
        if target.receipt != receipt { target.receipt = receipt }
        vehicle.noteReading(target.odometer)
        do {
            try context.save()
            dismiss()
        } catch {
            context.rollback()
            saveFailed = true
        }
    }
}
