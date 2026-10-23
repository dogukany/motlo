//
//  ExpenseEditor.swift
//  motlo
//
//  Writing an expense down, the way iOS asks for something: the amount large at
//  the top with what this kind of expense cost last time, then what it was and
//  when, then the reading and a note, then its receipts. The category defaults
//  to whatever this vehicle was last spent on. Opened for a reminder, it starts
//  in what the reminder is written down as, and saving it is what marks the
//  reminder done.
//

import SwiftData
import SwiftUI

struct ExpenseEditor: View {
    let expense: Expense?
    /// The reminder this expense does, marked done when it is saved.
    let completing: Reminder?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @FocusState private var focus: Field?
    @State private var vehicle: Vehicle
    @State private var amount: String
    @State private var category: ExpenseCategory
    @State private var date: Date
    @State private var odometer: String
    @State private var notes: String
    @State private var files = PendingFiles()
    @State private var saveFailed = false

    private enum Field {
        case amount, odometer, notes
    }

    init(vehicle: Vehicle, expense: Expense?, completing reminder: Reminder? = nil) {
        let owner = expense?.vehicle ?? vehicle
        self.expense = expense
        self.completing = reminder
        _vehicle = State(initialValue: owner)
        _category = State(initialValue: expense?.category ?? reminder?.expenseCategory
            ?? owner.sortedExpenses.first?.category ?? .fuel)
        _amount = State(initialValue: expense.map {
            NumberText.text(Money.decimal($0.amountMinor, currency: owner.currencyCode),
                            fractionDigits: MinorUnits.fractionDigits(currency: owner.currencyCode))
        } ?? "")
        _odometer = State(initialValue: expense?.odometer.map(String.init) ?? "")
        _date = State(initialValue: expense?.date ?? .now)
        _notes = State(initialValue: expense?.notes ?? reminder.flatMap(Self.note(for:)) ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                amountSection
                Section {
                    Picker(selection: $category) {
                        ForEach(ExpenseCategory.allCases, id: \.self) { option in
                            Label { Text(option.title) } icon: { Image(systemName: option.systemImage) }
                                .tag(option)
                        }
                    } label: {
                        Text("Category")
                    }
                    DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
                    if expense == nil && completing == nil && vehicles.count > 1 {
                        Picker("Vehicle", selection: $vehicle) {
                            ForEach(vehicles) { Text(verbatim: $0.displayName).tag($0) }
                        }
                    }
                }
                Section {
                    FieldRow(title: "Odometer", suffix: Distance.symbol) {
                        NumberField(title: "Odometer", text: $odometer, prompt: Text("Optional"))
                            .focused($focus, equals: .odometer)
                    }
                    TextField("Note", text: $notes, prompt: Text("Station, workshop, anything"), axis: .vertical)
                        .lineLimit(1...4)
                        .focused($focus, equals: .notes)
                } footer: {
                    if let current = vehicle.odometer {
                        Text("Last reading \(Distance.format(current))")
                    }
                }
                PendingFilesSection(attachments: expense?.attachments, pending: $files)
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .alert("Couldn't save", isPresented: $saveFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Please try again.")
            }
            .onAppear {
                if expense == nil { focus = .amount }
            }
        }
    }

    private var title: Text {
        if let completing { return Text(verbatim: completing.title) }
        return expense == nil ? Text("New Expense") : Text("Edit Expense")
    }

    /// The reminder's own name, or its kind's when the category does not say it.
    private static func note(for reminder: Reminder) -> String? {
        if let name = reminder.name?.nonEmpty { return name }
        return reminder.expenseCategory == .other ? reminder.title : nil
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel", role: .cancel) { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
            Button("Save", action: save).disabled(minorAmount <= 0)
        }
        // The number pads have no return key.
        ToolbarItemGroup(placement: .keyboard) {
            if focus == .amount || focus == .odometer {
                Spacer()
                Button("Done") { focus = nil }
            }
        }
    }

    // MARK: - The amount

    /// The amount large, in the vehicle's currency, and what this kind of
    /// expense cost last time.
    private var amountSection: some View {
        Section {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: Money.symbol(vehicle.currencyCode))
                    .font(.title.weight(.semibold))
                    .foregroundStyle(.secondary)
                NumberField(title: "Amount", text: $amount, fractionDigits: fractionDigits, prompt: Text(verbatim: "0"))
                    .font(.system(size: 44, weight: .semibold))
                    .monospacedDigit()
                    .focused($focus, equals: .amount)
            }
            .padding(.vertical, 4)
        } footer: {
            if let hint { Text(verbatim: hint) }
        }
    }

    private var fractionDigits: Int { MinorUnits.fractionDigits(currency: vehicle.currencyCode) }

    private var hint: String? {
        let last = vehicle.sortedExpenses.first { $0.category == category && $0.id != expense?.id }
        return last.map { last in
            let paid = "\(Money.format(last.amountMinor, currency: vehicle.currencyCode)) · \(last.date.short)"
            return String(localized: "Last time \(paid)")
        }
    }

    private var minorAmount: Int {
        NumberText.decimal(amount).map { Money.minor($0, currency: vehicle.currencyCode) } ?? 0
    }

    // MARK: - Save

    private func save() {
        let target = expense ?? Expense(vehicle: vehicle)
        if expense == nil { context.insert(target) }
        let reading = NumberText.int(odometer) ?? 0
        target.category = category
        target.amountMinor = minorAmount
        target.date = date
        target.odometer = reading > 0 ? reading : nil
        target.notes = notes.nonEmpty
        files.apply(to: target.attachments, in: context) { $0.expense = target }
        if let completing {
            completing.complete(on: date, odometer: [target.odometer, vehicle.odometer].compactMap { $0 }.max())
        }
        do {
            try context.save()
            dismiss()
        } catch {
            context.rollback()
            saveFailed = true
        }
    }
}
