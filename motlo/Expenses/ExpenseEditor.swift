//
//  ExpenseEditor.swift
//  motlo
//
//  Writing an expense down, one task on one screen: the amount large
//  in the middle with what this kind of expense cost last time, motlo's own
//  keypad under it and Save under the thumb. The category is one tap, with the
//  ledger's icons, defaulting to whatever this vehicle was last spent on; the
//  date, a reading and a note are chips above the keys. The odometer chip turns
//  the keypad to the reading, which moves the vehicle's odometer forward.
//

import SwiftData
import SwiftUI

struct ExpenseEditor: View {
    let expense: Expense?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @State private var vehicle: Vehicle
    @State private var amount: KeypadEntry
    @State private var reading: KeypadEntry
    @State private var target = Target.amount
    @State private var category: ExpenseCategory
    @State private var date: Date
    @State private var notes: String
    @State private var notesDraft = ""
    @State private var editingNotes = false
    @State private var pickingDate = false
    @State private var saveFailed = false

    /// What the keypad is typing into.
    private enum Target {
        case amount
        case odometer
    }

    /// Up to hundreds of billions: room for any real expense, inside `MinorUnits.limit`.
    private static let amountDigits = 12
    private static let readingDigits = 7

    init(vehicle: Vehicle, expense: Expense?) {
        let owner = expense?.vehicle ?? vehicle
        let fractionDigits = MinorUnits.fractionDigits(currency: owner.currencyCode)
        self.expense = expense
        _vehicle = State(initialValue: owner)
        _category = State(initialValue: expense?.category ?? owner.sortedExpenses.first?.category ?? .fuel)
        _amount = State(initialValue: KeypadEntry(
            expense.map { Money.decimal($0.amountMinor, currency: owner.currencyCode) } ?? 0,
            fractionDigits: fractionDigits, maxWholeDigits: Self.amountDigits))
        _reading = State(initialValue: KeypadEntry(
            Decimal(expense?.odometer ?? 0), fractionDigits: 0, maxWholeDigits: Self.readingDigits))
        _date = State(initialValue: expense?.date ?? .now)
        _notes = State(initialValue: expense?.notes ?? "")
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                vehicleChip
                amountDisplay
                    .frame(maxHeight: .infinity)
                VStack(spacing: 8) {
                    categories
                    details
                }
                Keypad(entry: target == .amount ? $amount : $reading)
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                saveButton
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 8)
            }
            .navigationTitle(expense == nil ? "New Expense" : "Edit Expense")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .alert("Note", isPresented: $editingNotes) {
                TextField("Station, workshop, anything", text: $notesDraft)
                Button("Cancel", role: .cancel) {}
                Button("Done") { notes = notesDraft.trimmed }
            }
            .sheet(isPresented: $pickingDate) { datePicker }
            .alert("Couldn't save", isPresented: $saveFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Please try again.")
            }
            .onChange(of: vehicle.id) { changeCurrency() }
        }
        .presentationBackground(Color.canvas)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel", systemImage: "xmark", role: .cancel) { dismiss() }
        }
    }

    // MARK: - The vehicle

    /// Which car this is for; a new expense can be moved to another one.
    @ViewBuilder
    private var vehicleChip: some View {
        if expense == nil && vehicles.count > 1 {
            Menu {
                Picker("Vehicle", selection: $vehicle) {
                    ForEach(vehicles) { Text($0.displayName).tag($0) }
                }
            } label: {
                EntryChip(title: Text(verbatim: vehicle.displayName), systemImage: "car.fill", trailingImage: "chevron.down")
            }
            .tint(.primary)
        } else {
            EntryChip(title: Text(verbatim: vehicle.displayName), systemImage: "car.fill")
        }
    }

    /// Another vehicle may count in another currency, with its own decimals.
    private func changeCurrency() {
        amount = KeypadEntry(amount.value, fractionDigits: MinorUnits.fractionDigits(currency: vehicle.currencyCode),
                             maxWholeDigits: Self.amountDigits)
    }

    // MARK: - The amount

    /// The amount, and under it what this kind of expense cost last time, or the
    /// last reading while one is typed.
    private var amountDisplay: some View {
        VStack(spacing: 8) {
            Button { target = .amount } label: {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(verbatim: Money.symbol(vehicle.currencyCode))
                        .font(.system(size: 30, weight: .semibold))
                        .foregroundStyle(.tertiary)
                    Text(verbatim: amount.formatted())
                        .font(.system(size: 64, weight: .semibold))
                        .foregroundStyle(amount.isEmpty ? .tertiary : .primary)
                        .contentTransition(.numericText())
                    if target == .amount {
                        Caret(height: 48)
                            .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 4 }
                    }
                }
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .padding(.horizontal, 24)
                .opacity(target == .amount ? 1 : 0.4)
                .animation(.snappy(duration: 0.2), value: amount)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Amount"))
            .accessibilityValue(Text(Money.format(minorAmount, currency: vehicle.currencyCode)))

            Text(verbatim: hint ?? " ")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    private var hint: String? {
        if target == .odometer {
            return vehicle.odometer.map { String(localized: "Last reading \(Distance.format($0))") }
        }
        let last = vehicle.sortedExpenses.first { $0.category == category && $0.id != expense?.id }
        return last.map { last in
            let paid = "\(Money.format(last.amountMinor, currency: vehicle.currencyCode)) · \(last.date.short)"
            return String(localized: "Last time \(paid)")
        }
    }

    private var minorAmount: Int {
        Money.minor(amount.value, currency: vehicle.currencyCode)
    }

    // MARK: - Category and details

    private var categories: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(ExpenseCategory.allCases, id: \.self) { option in
                        Button { category = option } label: {
                            EntryChip(title: Text(option.title), systemImage: option.systemImage,
                                      style: category == option ? .selected : .plain)
                        }
                        .buttonStyle(.plain)
                        .id(option)
                        .accessibilityAddTraits(category == option ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 16)
            }
            .scrollIndicators(.hidden)
            .onAppear { proxy.scrollTo(category) }
        }
    }

    private var details: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                Menu {
                    Button("Today") { date = .now }
                    Button("Yesterday") { date = Calendar.current.date(byAdding: .day, value: -1, to: .now) ?? .now }
                    Button("Another Day…", systemImage: "calendar") { pickingDate = true }
                } label: {
                    EntryChip(title: Text(dateTitle), systemImage: "calendar")
                }
                .tint(.primary)
                Button { target = target == .odometer ? .amount : .odometer } label: {
                    EntryChip(title: readingTitle, systemImage: "gauge.with.dots.needle.33percent",
                              style: target == .odometer ? .focused : .plain,
                              isPrompt: reading.isEmpty)
                }
                .buttonStyle(.plain)
                Button {
                    notesDraft = notes
                    editingNotes = true
                } label: {
                    EntryChip(title: notes.isEmpty ? Text("Note") : Text(verbatim: notes),
                              systemImage: "text.alignleft", isPrompt: notes.isEmpty)
                        .frame(maxWidth: 180)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
        }
        .scrollIndicators(.hidden)
    }

    private var dateTitle: String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return String(localized: "Today") }
        if calendar.isDateInYesterday(date) { return String(localized: "Yesterday") }
        return date.short
    }

    private var readingTitle: Text {
        reading.isEmpty ? Text("Odometer") : Text(verbatim: "\(reading.formatted()) \(Distance.symbol)")
    }

    private var datePicker: some View {
        DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
            .datePickerStyle(.graphical)
            .padding(.horizontal)
            .onChange(of: date) { pickingDate = false }
            .presentationDetents([.medium])
    }

    // MARK: - Save and delete

    private var saveButton: some View {
        Button(action: save) {
            Text("Save")
                .font(.headline)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.extraLarge)
        .tint(Color.brand)
        .disabled(minorAmount <= 0)
    }

    private func save() {
        let target = expense ?? Expense(vehicle: vehicle)
        if expense == nil { context.insert(target) }
        let odometer = NSDecimalNumber(decimal: reading.value).intValue
        target.category = category
        target.amountMinor = minorAmount
        target.date = date
        target.odometer = odometer > 0 ? odometer : nil
        target.notes = notes.nonEmpty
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
