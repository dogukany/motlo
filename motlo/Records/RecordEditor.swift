//
//  RecordEditor.swift
//  motlo
//
//  Writing down something that happened, the way iOS asks for something: the
//  amount large at the top with what this kind cost last time, then what it
//  was and when, then the reading and a note, then its receipts. As an
//  expense the amount is required; for something done (a service, a reminder
//  completed, a record edited) it is optional, so a service from before the
//  app needs no invented cost. Opened for a reminder, it starts in what the
//  reminder is written down as, and saving it links the record to the reminder
//  and moves that on. A cost is in the record's own currency: the vehicle's
//  when it is first entered, kept after that. Written down while a trip is
//  under way, a new record goes on that trip unless taken off it.
//

import SwiftData
import SwiftUI

struct RecordEditor: View {
    let record: VehicleRecord?
    /// The reminder this record completes, moved on when it is saved.
    let completing: Reminder?
    /// An expense: something paid, so the amount is required.
    let requiresAmount: Bool

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @FocusState private var focus: Field?
    @State private var vehicle: Vehicle
    @State private var amount: String
    @State private var kind: RecordKind
    @State private var date: Date
    @State private var odometer: String
    @State private var notes: String
    @State private var trip: Trip?
    @State private var files = PendingFiles()
    @State private var failure: PersistenceFailure?

    private enum Field {
        case amount, odometer, notes
    }

    /// - Parameters:
    ///   - kind: what a new record is; an expense starts in what this vehicle was last spent on.
    ///   - requiresAmount: on for an expense; off for something done, a completion or an edit.
    init(vehicle: Vehicle, record: VehicleRecord? = nil, kind: RecordKind? = nil, completing reminder: Reminder? = nil,
         trip: Trip? = nil, requiresAmount: Bool = false) {
        let owner = record?.vehicle ?? vehicle
        self.record = record
        self.completing = reminder
        self.requiresAmount = requiresAmount && record == nil && reminder == nil
        _vehicle = State(initialValue: owner)
        let lastPaid = owner.sortedRecords.first { $0.amount != nil }?.kind
        _kind = State(initialValue: record?.kind ?? reminder?.recordKind ?? kind ?? lastPaid ?? .fuel)
        _amount = State(initialValue: record.flatMap { record in
            record.amount.map { Money.text($0, currency: record.entryCurrencyCode) }
        } ?? "")
        _odometer = State(initialValue: record?.odometer.map(String.init) ?? "")
        _date = State(initialValue: record?.date ?? .now)
        _notes = State(initialValue: record?.notes ?? reminder.flatMap(Self.note(for:)) ?? "")
        let isNew = record == nil && reminder == nil
        _trip = State(initialValue: record?.trip ?? trip ?? (isNew ? owner.tripUnderWay : nil))
    }

    var body: some View {
        NavigationStack {
            Form {
                amountSection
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
                    if !tripChoices.isEmpty {
                        Picker("Trip", selection: $trip) {
                            Text("None").tag(Trip?.none)
                            ForEach(tripChoices) { Text(verbatim: $0.title).tag(Trip?.some($0)) }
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
                PendingFilesSection(attachments: record?.attachments, pending: $files)
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .persistenceAlert($failure)
            .onAppear {
                if requiresAmount { focus = .amount }
            }
            .onChange(of: vehicle.id) {
                if trip?.vehicle?.id != vehicle.id { trip = nil }
            }
        }
    }

    private var title: Text {
        if let completing { return Text(verbatim: completing.title) }
        if record != nil { return Text("Edit Record") }
        return requiresAmount ? Text("New Expense") : Text(kind.title)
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
            Button("Save", action: save).disabled(requiresAmount && enteredAmount <= 0)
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

    /// The amount large, in the record's currency, and what this kind cost last
    /// time; when it is optional, a word that it may stay blank.
    private var amountSection: some View {
        Section {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: Money.symbol(currencyCode))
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
                if !requiresAmount {
                    Text("Optional: leave it blank if you don't know what it cost.")
                }
                if let hint { Text(verbatim: hint) }
            }
        }
    }

    /// The car's latest trips, and the chosen one wherever it falls.
    private var tripChoices: [Trip] {
        var choices = Array(vehicle.sortedTrips.prefix(10))
        if let trip, !choices.contains(trip) { choices.append(trip) }
        return choices
    }

    /// The record's own currency once it has a cost; otherwise the vehicle's.
    private var currencyCode: String { record?.currencyCode ?? vehicle.defaultCurrencyCode }

    private var fractionDigits: Int { Amount.fractionDigits(currency: currencyCode) }

    /// What this kind cost the last time it had a cost.
    private var hint: String? {
        let last = vehicle.sortedRecords.first { $0.kind == kind && $0.id != record?.id && $0.amount != nil }
        guard let last, let amount = last.amount, let currency = last.currencyCode else { return nil }
        let paid = "\(Money.format(amount, currency: currency)) · \(last.date.short)"
        return String(localized: "Last time \(paid)")
    }

    private var enteredAmount: Int {
        Money.stored(amount, currency: currencyCode)
    }

    // MARK: - Save

    private func save() {
        let target = record ?? VehicleRecord(vehicle: vehicle, kind: kind)
        if record == nil { context.insert(target) }
        let reading = NumberText.int(odometer) ?? 0
        target.kind = kind
        target.date = Calendar.current.noon(of: date)
        target.odometer = reading > 0 ? reading : nil
        target.setAmount(enteredAmount > 0 ? enteredAmount : nil)
        target.notes = notes.nonEmpty
        target.trip = trip
        files.apply(to: target.attachments, in: context, owner: .record(target))
        if let completing {
            target.reminder = completing
            completing.complete(on: date, odometer: [target.odometer, vehicle.odometer].compactMap { $0 }.max())
        }
        do {
            try target.validate()
            try completing?.validate()
            try context.save()
            dismiss()
        } catch {
            context.rollback()
            failure = PersistenceFailure(error)
        }
    }
}
