//
//  DocumentEditor.swift
//  motlo
//
//  Adding a document, editing it, or renewing it, as an iOS form. What it is
//  (a registration, an insurance policy, an inspection, another paper) was
//  picked from the add menu and is its title; the form does not ask again. A
//  policy is named by its owner ("Kasko", "Full coverage"): how cover is
//  split into policies differs from country to country. Its name; for
//  insurance, who it is with and its number; for the rest, its number. A
//  policy or an inspection runs for a period: its start (the day the policy starts, the day the car
//  was inspected) and end, and what was done for it (the premium, the
//  inspection's cost and reading), all optional. Any other paper only says
//  until when it is valid, if it is. Then the reminder before it runs out, a
//  note and its files: the policy, the report. No country's papers are built
//  in, and nothing needs a cost: a paper from before the app is just written
//  down. A period's end follows its start a year on until it is set by hand.
//  Renewing moves the same document on to its next period: the new dates are
//  written over the old ones. Adding or renewing a policy or an inspection with
//  a premium, a cost or a reading also writes that down as a record linked to
//  it, on the day the period starts or today if it starts later; after that
//  the record is edited on its own. A new policy or inspection first offers
//  the car's own to renew instead.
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
    @Environment(\.currency) private var currency
    @Environment(AppRouter.self) private var router
    @FocusState private var focus: Field?
    let kind: DocumentKind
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

    init(vehicle: Vehicle, document: Document? = nil, kind: DocumentKind = .registration,
         mode: Mode = .add) {
        self.vehicle = vehicle
        self.document = mode == .add ? nil : document
        self.mode = document == nil ? .add : mode
        let renewing = self.mode == .renew
        let editing = self.mode == .edit
        let kind = document?.kind ?? kind
        self.kind = kind
        _title = State(initialValue: document?.title ?? "")
        _issuer = State(initialValue: document?.issuer ?? "")
        _number = State(initialValue: document?.number ?? "")
        // Renewed, the next period starts the day this one ends.
        let start = (renewing ? document?.validUntil : document?.validFrom) ?? .now
        let setEnd = editing ? document?.validUntil : nil
        _start = State(initialValue: start)
        _expires = State(initialValue: renewing || document?.validUntil != nil)
        _end = State(initialValue: setEnd ?? Self.yearAfter(renewing ? document?.validUntil ?? start : start))
        _endIsSet = State(initialValue: setEnd != nil)
        _amount = State(initialValue: "")
        _odometer = State(initialValue: "")
        _reminds = State(initialValue: document?.remindsBeforeExpiry ?? kind.hasPeriod)
        _notes = State(initialValue: document?.notes ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                if mode == .add, isPeriod { renewSection }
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
                PendingFilesSection(attachments: document?.attachments, pending: $files)
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .persistenceAlert($failure)
            .onChange(of: start) {
                if !endIsSet { end = Self.yearAfter(start) }
            }
        }
    }

    private var isInsurance: Bool { kind == .insurance }

    /// A policy or an inspection: valid for a period, renewed period after period.
    private var isPeriod: Bool { kind.hasPeriod }

    /// The car's own policies or inspection, to renew rather than add another
    /// beside them: the old one's end would otherwise come up as passed.
    @ViewBuilder
    private var renewSection: some View {
        let renewable = vehicle.renewable(kind)
        if !renewable.isEmpty {
            Section {
                ForEach(renewable, id: \.id) { document in
                    Button { router.sheet = .renewing(document) } label: {
                        LabeledContent {
                            Text("Renew").foregroundStyle(Color.brand)
                        } label: {
                            Text(verbatim: document.displayTitle).foregroundStyle(Color.ink)
                            if let end = document.validUntil {
                                Text("Ends \(end.short)").foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            } footer: {
                if kind == .insurance {
                    Text("Renewing moves it on to its next period. Add a new one only for another policy.")
                } else {
                    Text("Renewing moves it on to its next period, instead of adding another beside it.")
                }
            }
        }
    }

    /// Its name; what it is is the form's title.
    private var whatSection: some View {
        Section {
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
        case .insurance: Text("Such as Liability, Full coverage")
        default: Text("Optional")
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
            // The period's record is written down once; after that it is edited on its own.
            if mode != .edit {
                if !isInsurance {
                    FieldRow(title: "Odometer", suffix: vehicle.distanceUnit.symbol) {
                        NumberField(title: "Odometer", text: $odometer, prompt: Text("Optional"))
                            .focused($focus, equals: .odometer)
                    }
                }
                FieldRow(title: isInsurance ? "Premium" : "Amount", suffix: Money.symbol(currency)) {
                    NumberField(title: isInsurance ? "Premium" : "Amount", text: $amount,
                                fractionDigits: Amount.fractionDigits(currency: currency),
                                prompt: Text("Optional"))
                        .focused($focus, equals: .amount)
                }
            }
        } footer: {
            if mode != .edit && isInsurance {
                Text("A premium you enter is kept in the records, on the day the policy starts or today if it starts later.")
            } else if mode != .edit {
                Text("A cost or reading you enter is kept in the records on the inspection date.")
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
        case (.add, _): Text(kind.title)
        case (.edit, .insurance): Text("Edit Policy")
        case (.edit, _): Text("Edit Document")
        case (.renew, .insurance): Text("Renew Policy")
        case (.renew, .inspection): Text("Renew Inspection")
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

    private static func yearAfter(_ date: Date) -> Date {
        Calendar.current.date(byAdding: .year, value: 1, to: date) ?? date
    }

    // MARK: - Save

    private func save() {
        let calendar = Calendar.current
        let target = document ?? Document(kind: kind, vehicle: vehicle)
        if document == nil { context.insert(target) }
        target.kind = kind
        target.title = title.nonEmpty
        target.issuer = issuer.nonEmpty
        target.number = number.nonEmpty
        if isPeriod {
            target.validFrom = calendar.noon(of: start)
            target.validUntil = calendar.noon(of: max(end, start))
        } else {
            // Any other paper only says until when it is valid.
            target.validFrom = nil
            target.validUntil = expires ? calendar.noon(of: end) : nil
        }
        target.remindsBeforeExpiry = reminds
        target.notes = notes.nonEmpty
        let record = savePaidRecord(on: target)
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

    /// What was paid or done for the new period, when a premium, a cost or a
    /// reading was entered: on the day it starts, or today if it starts later.
    private func savePaidRecord(on target: Document) -> VehicleRecord? {
        guard isPeriod, mode != .edit else { return nil }
        let stored = Money.stored(amount, currency: currency)
        let reading = isInsurance ? nil : NumberText.positiveInt(odometer)
        guard stored > 0 || reading != nil else { return nil }
        let record = VehicleRecord(vehicle: vehicle, kind: target.recordKind, date: min(start, .now))
        record.document = target
        record.odometer = reading
        record.amount = stored > 0 ? stored : nil
        context.insert(record)
        return record
    }
}
