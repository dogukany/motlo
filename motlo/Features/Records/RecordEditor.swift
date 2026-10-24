//
//  RecordEditor.swift
//  motlo
//
//  Writing down something that happened, the way iOS asks for something: the
//  amount large at the top with what this kind cost last time, then what it
//  was and when, then the reading and a note, then its receipts. The amount is
//  always optional: left blank, the cost isn't known (a service from before
//  the app, one under warranty). Opened for a reminder, it starts in what the
//  reminder is written down as and links the record to it; a repeating one
//  asks for its next due day, offered as its interval after the day it was
//  due, and a one-off one is closed. Written down while a trip is under way,
//  a new record starts on that trip; the Trip picker shows it and takes it off.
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
    @State private var notes: String
    @State private var trip: Trip?
    /// The completed reminder's next due day, when it repeats.
    @State private var nextDue: Date
    @State private var files = PendingFiles()
    @State private var failure: PersistenceFailure?

    private enum Field {
        case amount, odometer, notes
    }

    /// - Parameter kind: what a new record is; fuel unless said.
    init(vehicle: Vehicle, record: VehicleRecord? = nil, kind: RecordKind = .fuel, completing reminder: Reminder? = nil,
         trip: Trip? = nil, currency: String) {
        let owner = record?.vehicle ?? vehicle
        self.record = record
        self.completing = reminder
        _vehicle = State(initialValue: owner)
        _kind = State(initialValue: record?.kind ?? reminder?.recordKind ?? kind)
        _amount = State(initialValue: record?.amount.map { Money.text($0, currency: currency) } ?? "")
        _odometer = State(initialValue: record?.odometer.map(String.init) ?? "")
        _date = State(initialValue: record?.date ?? .now)
        _notes = State(initialValue: record?.notes ?? reminder.flatMap(Self.note(for:)) ?? "")
        let isNew = record == nil && reminder == nil
        _trip = State(initialValue: record?.trip ?? trip ?? (isNew ? owner.tripUnderWay : nil))
        _nextDue = State(initialValue: reminder?.offeredNextDueDate() ?? .now)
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
                if let completing, completing.repeats {
                    Section {
                        DatePicker("Next Due Date", selection: $nextDue, displayedComponents: .date)
                    } footer: {
                        Text("""
                            Offered as the next one after today, every \(completing.repeatMonths ?? 0) months \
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
            .onChange(of: vehicle.id) {
                if trip?.vehicle?.id != vehicle.id { trip = nil }
            }
        }
    }

    private var title: Text {
        if let completing { return Text(verbatim: completing.title) }
        if record != nil { return Text("Edit Record") }
        return Text("New Expense")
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
            if focus == .amount || focus == .odometer {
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

    /// The car's latest trips, and the chosen one wherever it falls.
    private var tripChoices: [Trip] {
        var choices = Array(vehicle.sortedTrips.prefix(10))
        if let trip, !choices.contains(trip) { choices.append(trip) }
        return choices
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

    // MARK: - Save

    private func save() {
        let target = record ?? VehicleRecord(vehicle: vehicle, kind: kind)
        if record == nil { context.insert(target) }
        target.kind = kind
        target.date = Calendar.current.noon(of: date)
        target.odometer = NumberText.positiveInt(odometer)
        target.amount = enteredAmount > 0 ? enteredAmount : nil
        target.notes = notes.nonEmpty
        target.trip = trip
        files.apply(to: target.attachments, in: context, owner: .record(target))
        if let completing {
            target.reminder = completing
            if completing.repeats {
                completing.dueDate = Calendar.current.noon(of: nextDue)
            } else {
                completing.closedAt = target.date
            }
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
