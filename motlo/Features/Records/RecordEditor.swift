//
//  RecordEditor.swift
//  motlo
//
//  Writing down something that happened, the way iOS asks for something: the
//  amount large at the top with what this kind cost last time, then what it
//  was and when, then the reading and a note, then its receipts. The amount is
//  always optional: left blank, the cost isn't known (a service from before
//  the app, one under warranty). Fuel also asks how much was bought, in the
//  unit of the car's last fill (litres, gallons or kilowatt-hours), with what
//  one unit cost worked out below, and whether the tank was filled; also
//  optional. A premium or an inspection fee belongs to one of the car's
//  policies or inspections, picked in the form (the only one there is, to
//  begin with); that is how instalments land on their policy.
//  Opened for a reminder, it starts in what the reminder is written down as
//  and links the record to it; a new record of a kind with an open reminder
//  offers to complete it the same way, on to begin with when it is due or
//  close. Completing a repeating one asks for its next due day, offered as
//  its interval after the day it was due; a one-off one is closed.
//

import SwiftData
import SwiftUI

struct RecordEditor: View {
    let record: VehicleRecord?
    /// The reminder this record completes: given its next due day or closed when it is saved.
    let completing: Reminder?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.currency) private var currency
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @FocusState private var focus: Field?
    @State private var vehicle: Vehicle
    @State private var amount: String
    @State private var kind: RecordKind
    @State private var date: Date
    @State private var odometer: String
    @State private var quantity: String
    @State private var quantityUnit: QuantityUnit
    @State private var isFullTank: Bool
    @State private var notes: String
    /// The policy or inspection a premium or fee belongs to.
    @State private var document: Document?
    /// Whether a new record also completes `candidate`, the open reminder of its kind.
    @State private var completesCandidate: Bool
    /// The completed reminder's next due day, when it repeats.
    @State private var nextDue: Date
    @State private var files = PendingFiles()
    @State private var failure: PersistenceFailure?

    private enum Field {
        case amount, quantity, odometer, notes
    }

    /// - Parameter kind: what a new record is; fuel unless said.
    init(vehicle: Vehicle, record: VehicleRecord? = nil, kind: RecordKind = .fuel, completing reminder: Reminder? = nil,
         currency: String) {
        let owner = record?.vehicle ?? vehicle
        self.record = record
        self.completing = reminder
        _vehicle = State(initialValue: owner)
        let kind = record?.kind ?? reminder?.recordKind ?? kind
        _kind = State(initialValue: kind)
        _amount = State(initialValue: record?.amount.map { Money.text($0, currency: currency) } ?? "")
        _odometer = State(initialValue: record?.odometer.map(String.init) ?? "")
        _quantity = State(initialValue: record?.quantity.map {
            NumberText.text(Quantity.decimal($0), fractionDigits: Quantity.fractionDigits)
        } ?? "")
        _quantityUnit = State(initialValue: record?.quantityUnit ?? owner.lastQuantityUnit ?? .device)
        _isFullTank = State(initialValue: record?.isFullTank ?? true)
        _date = State(initialValue: record?.date ?? .now)
        _notes = State(initialValue: record?.notes ?? reminder.flatMap(Self.note(for:)) ?? "")
        _document = State(initialValue: record == nil ? Self.onlyDocument(for: kind, of: owner) : record?.document)
        let candidate = record == nil && reminder == nil ? Self.openReminder(for: kind, of: owner) : nil
        _completesCandidate = State(initialValue: Self.isDueOrClose(candidate))
        _nextDue = State(initialValue: (reminder ?? candidate)?.offeredNextDueDate() ?? .now)
    }

    var body: some View {
        NavigationStack {
            Form {
                amountSection
                if kind == .fuel { fuelSection }
                Section {
                    Picker(selection: $kind) {
                        ForEach(kindChoices, id: \.self) { option in
                            Label { Text(option.title) } icon: { Image(systemName: option.systemImage) }
                                .tag(option)
                        }
                    } label: {
                        Text("Category")
                    }
                    DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
                    if record == nil && completing == nil && vehicles.count > 1 {
                        Picker("Vehicle", selection: $vehicle) {
                            ForEach(vehicles) { Text(verbatim: $0.displayName).tag($0) }
                        }
                    }
                    if !documentChoices.isEmpty {
                        Picker(kind == .insurance ? "Policy" : "Inspection", selection: $document) {
                            Text("None").tag(Document?.none)
                            ForEach(documentChoices, id: \.id) { Text(verbatim: $0.displayTitle).tag(Document?.some($0)) }
                        }
                    }
                }
                Section {
                    FieldRow(title: "Odometer", suffix: vehicle.distanceUnit.symbol) {
                        NumberField(title: "Odometer", text: $odometer, prompt: Text("Optional"))
                            .focused($focus, equals: .odometer)
                    }
                    TextField("Note", text: $notes, prompt: Text("Station, workshop, anything"), axis: .vertical)
                        .lineLimit(1...4)
                        .focused($focus, equals: .notes)
                } footer: {
                    if let current = vehicle.odometer {
                        Text("Last reading \(vehicle.distanceUnit.format(current))")
                    }
                }
                if let candidate {
                    Section {
                        Toggle(isOn: $completesCandidate.animation()) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Complete Reminder")
                                Text(verbatim: "\(candidate.title) · \(candidate.dueDate.short)")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                if let completed, completed.repeats {
                    Section {
                        DatePicker("Next Due Date", selection: $nextDue, displayedComponents: .date)
                    } footer: {
                        Text("""
                            Offered as the next one after today, every \(completed.repeatMonths ?? 0) months \
                            from its due date. Change it if need be.
                            """)
                    }
                }
                PendingFilesSection(attachments: record?.attachments, pending: $files)
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .persistenceAlert($failure)
            .onAppear {
                if record == nil && completing == nil { focus = .amount }
            }
            .onChange(of: kind) { followKindAndVehicle() }
            .onChange(of: vehicle.id) {
                followKindAndVehicle()
                if record == nil { quantityUnit = vehicle.lastQuantityUnit ?? .device }
            }
        }
    }

    private var title: Text {
        if let completing { return Text(verbatim: completing.title) }
        if record != nil { return Text("Edit Record") }
        return Text("New Expense")
    }

    /// The car's policies, for a premium; its inspections, for an inspection fee.
    private var documentChoices: [Document] { Self.documents(for: kind, of: vehicle) }

    /// The open reminder a new record of this kind would complete.
    private var candidate: Reminder? {
        record == nil && completing == nil ? Self.openReminder(for: kind, of: vehicle) : nil
    }

    /// The reminder this record completes, if any: the one it was opened for,
    /// or the open one of its kind when that is switched on.
    private var completed: Reminder? {
        completing ?? (completesCandidate ? candidate : nil)
    }

    /// Another kind or car: the document and the reminder offered start over.
    private func followKindAndVehicle() {
        if let document, !documentChoices.contains(document) {
            self.document = Self.onlyDocument(for: kind, of: vehicle)
        } else if document == nil, record == nil {
            document = Self.onlyDocument(for: kind, of: vehicle)
        }
        completesCandidate = Self.isDueOrClose(candidate)
        if let candidate, let offered = candidate.offeredNextDueDate() { nextDue = offered }
    }

    private static func documents(for kind: RecordKind, of vehicle: Vehicle) -> [Document] {
        switch kind {
        case .insurance: vehicle.sortedDocuments.filter { $0.kind == .insurance }
        case .inspection: vehicle.sortedDocuments.filter { $0.kind == .inspection }
        default: []
        }
    }

    /// The car's only policy or inspection for this kind, picked to begin with.
    private static func onlyDocument(for kind: RecordKind, of vehicle: Vehicle) -> Document? {
        let documents = documents(for: kind, of: vehicle)
        return documents.count == 1 ? documents.first : nil
    }

    /// The nearest open reminder written down as this kind. Not for "other":
    /// any odd expense would otherwise complete any odd reminder.
    private static func openReminder(for kind: RecordKind, of vehicle: Vehicle) -> Reminder? {
        guard kind != .other else { return nil }
        return vehicle.openReminders.filter { $0.recordKind == kind }.min { $0.dueDate < $1.dueDate }
    }

    /// Due or close, as the Garage colours it: then completing it is the likely intent.
    private static func isDueOrClose(_ reminder: Reminder?) -> Bool {
        guard let reminder else { return false }
        return Due.status(daysLeft: Due.daysLeft(until: reminder.dueDate, now: .now)) != .upcoming
    }

    /// What a record can be; a bare reading only when it already is one.
    private var kindChoices: [RecordKind] {
        kind == .odometer ? RecordKind.allCases : RecordKind.costKinds
    }

    /// The reminder's own name, or its kind's when the record's kind does not say it.
    private static func note(for reminder: Reminder) -> String? {
        if let name = reminder.name?.nonEmpty { return name }
        return reminder.recordKind == .other ? reminder.title : nil
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel", role: .cancel) { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
            Button("Save", action: save)
        }
        // The number pads have no return key.
        ToolbarItemGroup(placement: .keyboard) {
            if focus == .amount || focus == .quantity || focus == .odometer {
                Spacer()
                Button("Done") { focus = nil }
            }
        }
    }

    // MARK: - The amount

    /// The amount large, and what this kind cost last time; a word that it may stay blank.
    private var amountSection: some View {
        Section {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: Money.symbol(currency))
                    .font(.title.weight(.semibold))
                    .foregroundStyle(.secondary)
                NumberField(title: "Amount", text: $amount, fractionDigits: fractionDigits, prompt: Text(verbatim: "0"))
                    .font(.system(size: 44, weight: .semibold))
                    .monospacedDigit()
                    .focused($focus, equals: .amount)
            }
            .padding(.vertical, 4)
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                Text("Optional: leave it blank if you don't know what it cost.")
                if let hint { Text(verbatim: hint) }
            }
        }
    }

    private var fractionDigits: Int { Amount.fractionDigits(currency: currency) }

    /// What this kind cost the last time it had a cost.
    private var hint: String? {
        let last = vehicle.sortedRecords.first { $0.kind == kind && $0.id != record?.id && $0.amount != nil }
        guard let last, let amount = last.amount else { return nil }
        let paid = "\(Money.format(amount, currency: currency)) · \(last.date.short)"
        return String(localized: "Last time \(paid)")
    }

    private var enteredAmount: Int {
        Money.stored(amount, currency: currency)
    }

    // MARK: - Fuel

    /// How much was bought, in a unit picked beside it, and whether it filled the tank.
    private var fuelSection: some View {
        Section {
            HStack(spacing: 8) {
                Text("Quantity").layoutPriority(1)
                NumberField(title: "Quantity", text: $quantity, fractionDigits: Quantity.fractionDigits,
                            prompt: Text("Optional"))
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .focused($focus, equals: .quantity)
                quantityUnitMenu
            }
            Toggle(isOn: $isFullTank) { Text(quantityUnit.fullTitle) }
        } footer: {
            if let enteredQuantity, enteredAmount > 0,
               let price = Money.unitPrice(amount: enteredAmount, quantity: enteredQuantity, unit: quantityUnit,
                                           currency: currency) {
                Text("Unit price \(price)")
            }
        }
    }

    private var quantityUnitMenu: some View {
        Menu {
            Picker("Unit", selection: $quantityUnit) {
                ForEach(QuantityUnit.allCases, id: \.self) { Text($0.title).tag($0) }
            }
        } label: {
            HStack(spacing: 3) {
                Text(verbatim: quantityUnit.symbol)
                Image(systemName: "chevron.up.chevron.down").font(.caption2.weight(.semibold))
            }
            .contentShape(.rect)
        }
        // Grey like the km beside the reading, not the tint a form gives a menu.
        .tint(.secondary)
        .accessibilityLabel(Text("Unit"))
        .accessibilityValue(Text(quantityUnit.title))
    }

    /// What was typed, stored; nil when blank, zero or not fuel.
    private var enteredQuantity: Int? {
        guard kind == .fuel else { return nil }
        return NumberText.decimal(quantity).flatMap(Quantity.stored)
    }

    // MARK: - Save

    private func save() {
        let target = record ?? VehicleRecord(vehicle: vehicle, kind: kind)
        if record == nil { context.insert(target) }
        target.kind = kind
        target.date = Calendar.current.noon(of: date)
        target.odometer = NumberText.positiveInt(odometer)
        target.amount = enteredAmount > 0 ? enteredAmount : nil
        target.quantity = enteredQuantity
        target.quantityUnitRaw = enteredQuantity == nil ? nil : quantityUnit.rawValue
        target.isFullTank = kind == .fuel ? isFullTank : true
        target.notes = notes.nonEmpty
        target.document = document.flatMap { documentChoices.contains($0) ? $0 : nil }
        files.apply(to: target.attachments, in: context, owner: .record(target))
        if let completed {
            target.reminder = completed
            if completed.repeats {
                completed.dueDate = Calendar.current.noon(of: nextDue)
            } else {
                completed.closedAt = target.date
            }
        }
        do {
            try target.validate()
            try completed?.validate()
            try context.save()
            dismiss()
        } catch {
            context.rollback()
            failure = PersistenceFailure(error)
        }
    }
}
