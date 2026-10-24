//
//  DocumentEditor.swift
//  motlo
//
//  Adding a document, editing it, or renewing it, as an iOS form: what it is
//  (and for insurance, what it covers) and its name; for insurance, who it is
//  with and its number; for the rest, its number. A policy or an inspection
//  runs for a period: its start (the day the policy starts, the day the car
//  was inspected) and end, and what was done for it (the premium, the
//  inspection's cost and reading), all optional. Any other paper only says
//  until when it is valid, if it is. Then the reminder before it runs out, a
//  note and its files: the policy, the report. No country's papers are built
//  in, and nothing needs a cost: a paper from before the app is just written
//  down. A period's end follows its start a year on until it is set by hand.
//  Renewing saves the next period and the record of what was done (the
//  inspection passed, the premium paid, its cost optional) together, and
//  leaves this period as it was.
//

import SwiftData
import SwiftUI

struct DocumentEditor: View {
    enum Mode {
        case add, edit, renew
    }

    let vehicle: Vehicle
    let document: Document?
    let mode: Mode

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focus: Field?
    @State private var kind: DocumentKind
    @State private var coverage: InsuranceCoverage
    @State private var title: String
    @State private var issuer: String
    @State private var number: String
    @State private var start: Date
    @State private var expires: Bool
    @State private var end: Date
    /// Once a period's end is set by hand, a new start no longer moves it.
    @State private var endIsSet: Bool
    @State private var amount: String
    @State private var odometer: String
    @State private var reminds: Bool
    @State private var notes: String
    @State private var files = PendingFiles()
    @State private var failure: PersistenceFailure?

    private enum Field {
        case title, issuer, number, amount, odometer, notes
    }

    init(vehicle: Vehicle, document: Document? = nil, kind: DocumentKind = .registration, mode: Mode = .add) {
        self.vehicle = vehicle
        self.document = mode == .add ? nil : document
        self.mode = document == nil ? .add : mode
        let renewing = self.mode == .renew
        let editing = self.mode == .edit
        let kind = document?.kind ?? kind
        _kind = State(initialValue: kind)
        _coverage = State(initialValue: document?.coverage ?? .liability)
        _title = State(initialValue: document?.title ?? "")
        _issuer = State(initialValue: document?.issuer ?? "")
        _number = State(initialValue: renewing ? "" : document?.number ?? "")
        let start = (renewing ? document?.validUntil : document?.validFrom) ?? .now
        let setEnd = editing ? document?.validUntil : nil
        _start = State(initialValue: start)
        _expires = State(initialValue: renewing || document?.validUntil != nil)
        _end = State(initialValue: setEnd ?? Self.yearAfter(start))
        _endIsSet = State(initialValue: setEnd != nil)
        let record = editing ? document?.periodRecord : nil
        _amount = State(initialValue: record.flatMap { record in
            record.amount.map { Money.text($0, currency: record.entryCurrencyCode) }
        } ?? "")
        _odometer = State(initialValue: record?.odometer.map(String.init) ?? "")
        _reminds = State(initialValue: document?.remindsBeforeExpiry ?? Self.isPeriod(kind))
        _notes = State(initialValue: renewing ? "" : document?.notes ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                whatSection
                if isInsurance {
                    Section {
                        FieldRow(title: "Insurer") {
                            TextField("Insurer", text: $issuer, prompt: Text("Optional"))
                                .focused($focus, equals: .issuer)
                        }
                        numberField
                    }
                } else {
                    Section { numberField }
                }
                if isPeriod {
                    periodSection
                } else {
                    expirySection
                }
                // Nothing to remind about without an end.
                if isPeriod || expires {
                    Section {
                        Toggle("Remind Me", isOn: $reminds)
                    } footer: {
                        Text("30, 7 and 1 days before it ends, and on the day.")
                    }
                }
                Section {
                    TextField("Note", text: $notes, axis: .vertical)
                        .lineLimit(1...4)
                        .focused($focus, equals: .notes)
                }
                PendingFilesSection(attachments: mode == .edit ? document?.attachments : nil, pending: $files)
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .persistenceAlert($failure)
            .onChange(of: start) {
                if !endIsSet { end = Self.yearAfter(start) }
            }
            .onChange(of: kind) {
                // A new policy or inspection reminds by default; other papers don't.
                if mode == .add { reminds = isPeriod }
            }
        }
    }

    private var isInsurance: Bool { kind == .insurance }

    /// A policy or an inspection: valid for a period, renewed period after period.
    private var isPeriod: Bool { Self.isPeriod(kind) }

    private static func isPeriod(_ kind: DocumentKind) -> Bool { kind == .insurance || kind == .inspection }

    /// What it is, its cover for insurance, and its name. Renewing keeps what it is.
    private var whatSection: some View {
        Section {
            // A renewal, or a period of a series, keeps the series' kind.
            if mode == .add || (mode == .edit && document?.hasOtherPeriods == false) {
                Picker("Type", selection: $kind) {
                    ForEach(DocumentKind.allCases, id: \.self) { option in
                        Label { Text(option.title) } icon: { Image(systemName: option.systemImage) }
                            .tag(option)
                    }
                }
                if isInsurance {
                    Picker(selection: $coverage) {
                        ForEach(InsuranceCoverage.allCases, id: \.self) { option in
                            Label { Text(option.title) } icon: { Image(systemName: option.systemImage) }
                                .tag(option)
                        }
                    } label: {
                        Text("Coverage")
                    }
                }
            }
            // Every field says what it is; the prompt only what goes in it.
            FieldRow(title: "Name") {
                TextField("Name", text: $title, prompt: titlePrompt)
                    .focused($focus, equals: .title)
            }
        }
    }

    private var titlePrompt: Text {
        switch kind {
        case .other: Text("Such as Emissions report")
        case .insurance: Text(coverage.title)
        case .registration, .inspection: Text("Optional")
        }
    }

    private var numberField: some View {
        let title: LocalizedStringKey = isInsurance ? "Policy Number" : "Number"
        return FieldRow(title: title) {
            TextField(title, text: $number, prompt: Text("Optional"))
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .focused($focus, equals: .number)
        }
    }

    /// A policy's or an inspection's period, and what was done for it.
    private var periodSection: some View {
        Section {
            DatePicker(isInsurance ? "Starts" : "Inspection Date", selection: $start, displayedComponents: .date)
            DatePicker(isInsurance ? "Ends" : "Valid Until", selection: endBinding, in: start...,
                       displayedComponents: .date)
            if !isInsurance {
                FieldRow(title: "Odometer", suffix: vehicle.distanceUnit.symbol) {
                    NumberField(title: "Odometer", text: $odometer, prompt: Text("Optional"))
                        .focused($focus, equals: .odometer)
                }
            }
            FieldRow(title: isInsurance ? "Premium" : "Amount", suffix: Money.symbol(amountCurrency)) {
                NumberField(title: isInsurance ? "Premium" : "Amount", text: $amount,
                            fractionDigits: Amount.fractionDigits(currency: amountCurrency),
                            prompt: Text("Optional"))
                    .focused($focus, equals: .amount)
            }
        } footer: {
            if isInsurance {
                Text("The premium, if you enter it, is kept in the records on the day the policy starts.")
            } else {
                Text("The inspection is kept in the records on its date, with its cost if you enter it.")
            }
        }
    }

    private var expirySection: some View {
        Section {
            Toggle("Expires", isOn: $expires.animation())
            if expires {
                DatePicker("Valid Until", selection: $end, displayedComponents: .date)
            }
        }
    }

    private var navigationTitle: Text {
        switch (mode, kind) {
        case (.add, .insurance): Text("New Policy")
        case (.edit, .insurance): Text("Edit Policy")
        case (.renew, .insurance): Text("Renew Policy")
        case (.add, .inspection): Text("New Inspection")
        case (.renew, .inspection): Text("Renew Inspection")
        case (.add, _): Text("New Document")
        case (.edit, _): Text("Edit Document")
        case (.renew, _): Text("Renew Document")
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel", role: .cancel) { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
            Button("Save", action: save).disabled(!canSave)
        }
        // The number pads have no return key.
        ToolbarItemGroup(placement: .keyboard) {
            if focus == .amount || focus == .odometer {
                Spacer()
                Button("Done") { focus = nil }
            }
        }
    }

    /// Something other than the kinds motlo names needs a name.
    private var canSave: Bool { kind != .other || title.nonEmpty != nil }

    private var endBinding: Binding<Date> {
        Binding {
            end
        } set: {
            end = $0
            endIsSet = true
        }
    }

    /// A cost already written down keeps its currency; a new one is in the vehicle's.
    private var amountCurrency: String {
        (mode == .edit ? document?.periodRecord?.currencyCode : nil) ?? vehicle.defaultCurrencyCode
    }

    private static func yearAfter(_ date: Date) -> Date {
        Calendar.current.date(byAdding: .year, value: 1, to: date) ?? date
    }

    // MARK: - Save

    private func save() {
        let calendar = Calendar.current
        let target: Document
        if mode == .edit, let document {
            target = document
        } else {
            target = Document(kind: kind, vehicle: vehicle)
            if mode == .renew { target.seriesID = document?.seriesKey }
            context.insert(target)
        }
        target.kind = kind
        target.coverage = isInsurance ? coverage : nil
        target.title = title.nonEmpty
        target.issuer = issuer.nonEmpty
        target.number = number.nonEmpty
        if isPeriod {
            target.validFrom = calendar.noon(of: start)
            target.validUntil = calendar.noon(of: max(end, start))
        } else {
            // A renewal starts where the last period ended, which orders the series.
            target.validFrom = switch mode {
            case .add: nil
            case .edit: document?.validFrom
            case .renew: calendar.noon(of: start)
            }
            target.validUntil = expires ? calendar.noon(of: end) : nil
        }
        target.remindsBeforeExpiry = reminds
        target.notes = notes.nonEmpty
        let record = savePeriodRecord(on: target)
        files.apply(to: target.attachments, in: context, owner: .document(target))
        do {
            try target.validate()
            try record?.validate()
            try context.save()
            dismiss()
        } catch {
            context.rollback()
            failure = PersistenceFailure(error)
        }
    }

    /// The record of what was done for the period, on the day it starts: always
    /// when renewing; otherwise only once there is a cost or a reading to keep.
    /// A cost cleared later leaves the record, without a cost.
    private func savePeriodRecord(on target: Document) -> VehicleRecord? {
        guard isPeriod else { return nil }
        let minor = Money.stored(amount, currency: amountCurrency)
        let reading = NumberText.int(odometer).flatMap { $0 > 0 ? $0 : nil }
        let record: VehicleRecord
        if mode == .edit, let existing = target.periodRecord {
            record = existing
        } else if mode == .renew || minor > 0 || reading != nil {
            record = VehicleRecord(vehicle: vehicle, kind: target.recordKind)
            record.document = target
            context.insert(record)
        } else {
            return nil
        }
        record.date = target.validFrom ?? Calendar.current.noon(of: .now)
        record.odometer = isInsurance ? record.odometer : reading
        record.setAmount(minor > 0 ? minor : nil)
        return record
    }
}
