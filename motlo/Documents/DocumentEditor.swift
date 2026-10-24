//
//  DocumentEditor.swift
//  motlo
//
//  Adding a document, editing it, or renewing it, as an iOS form: what it is
//  (and for insurance, what it covers) and its name; for insurance, who it is
//  with, its number, its period and its premium; for the rest, its number and
//  the day it runs out if it does; the reminder before it runs out, a note and
//  its files. No country's papers are built in. An insurance period's end
//  follows its start a year on until it is set by hand, and its premium is an
//  insurance expense linked to it, dated the day it starts. Renewing adds the
//  next period, from the day this one ends, and leaves this one as it was.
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
    /// Once an insurance period's end is set by hand, a new start no longer moves it.
    @State private var endIsSet: Bool
    @State private var premium: String
    @State private var reminds: Bool
    @State private var notes: String
    @State private var files = PendingFiles()
    @State private var failure: PersistenceFailure?

    private enum Field {
        case title, issuer, number, premium, notes
    }

    init(vehicle: Vehicle, document: Document? = nil, kind: DocumentKind = .registration, mode: Mode = .add) {
        self.vehicle = vehicle
        self.document = mode == .add ? nil : document
        self.mode = document == nil ? .add : mode
        let renewing = self.mode == .renew
        let editing = self.mode == .edit
        _kind = State(initialValue: document?.kind ?? kind)
        _coverage = State(initialValue: document?.coverage ?? .liability)
        _title = State(initialValue: document?.title ?? "")
        _issuer = State(initialValue: document?.issuer ?? "")
        _number = State(initialValue: renewing ? "" : document?.number ?? "")
        let start = (renewing ? document?.validUntil : document?.validFrom) ?? .now
        let setEnd = editing ? document?.validUntil : nil
        _start = State(initialValue: start)
        _expires = State(initialValue: renewing || document?.validUntil != nil || (document?.kind ?? kind) == .insurance)
        _end = State(initialValue: setEnd ?? Self.yearAfter(start))
        _endIsSet = State(initialValue: setEnd != nil)
        let premium = editing ? document?.premium : nil
        _premium = State(initialValue: premium.map {
            NumberText.text(Money.decimal($0.amountMinor, currency: $0.currencyCode),
                            fractionDigits: MinorUnits.fractionDigits(currency: $0.currencyCode))
        } ?? "")
        _reminds = State(initialValue: document?.remindsBeforeExpiry ?? true)
        _notes = State(initialValue: renewing ? "" : document?.notes ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                whatSection
                if isInsurance {
                    Section {
                        TextField("Insurer", text: $issuer, prompt: Text("Insurer"))
                            .focused($focus, equals: .issuer)
                        numberField
                    }
                    periodSection
                } else {
                    Section { numberField }
                    expirySection
                }
                // Nothing to remind about without an end.
                if isInsurance || expires {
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
        }
    }

    private var isInsurance: Bool { kind == .insurance }

    /// What it is, its cover for insurance, and its name. Renewing keeps what it is.
    private var whatSection: some View {
        Section {
            if mode != .renew {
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
            TextField("Name", text: $title, prompt: titlePrompt)
                .focused($focus, equals: .title)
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
        return TextField(title, text: $number,
                  prompt: isInsurance ? Text("Policy Number") : Text("Optional"))
            .textInputAutocapitalization(.characters)
            .autocorrectionDisabled()
            .focused($focus, equals: .number)
    }

    /// An insurance period, and its premium.
    private var periodSection: some View {
        Section {
            DatePicker("Starts", selection: $start, displayedComponents: .date)
            DatePicker("Ends", selection: endBinding, in: start..., displayedComponents: .date)
            FieldRow(title: "Premium", suffix: Money.symbol(premiumCurrency)) {
                NumberField(title: "Premium", text: $premium,
                            fractionDigits: MinorUnits.fractionDigits(currency: premiumCurrency),
                            prompt: Text("Optional"))
                    .focused($focus, equals: .premium)
            }
        } footer: {
            Text("The premium is added to the expenses on the day it starts.")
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
        switch (mode, isInsurance) {
        case (.add, true): Text("New Policy")
        case (.edit, true): Text("Edit Policy")
        case (.renew, true): Text("Renew Policy")
        case (.add, false): Text("New Document")
        case (.edit, false): Text("Edit Document")
        case (.renew, false): Text("Renew Document")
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
        // The decimal pad has no return key.
        ToolbarItemGroup(placement: .keyboard) {
            if focus == .premium {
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

    /// The premium keeps the currency it was paid in; a new one starts in the vehicle's.
    private var premiumCurrency: String {
        (mode == .edit ? document?.premium?.currencyCode : nil) ?? vehicle.defaultCurrencyCode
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
            context.insert(target)
        }
        target.kind = kind
        target.coverage = isInsurance ? coverage : nil
        target.title = title.nonEmpty
        target.issuer = issuer.nonEmpty
        target.number = number.nonEmpty
        if isInsurance {
            target.validFrom = calendar.noon(of: start)
            target.validUntil = calendar.noon(of: max(end, start))
        } else {
            // Only a renewed period starts where the last one ended.
            target.validFrom = mode == .renew ? calendar.noon(of: start) : (mode == .edit ? document?.validFrom : nil)
            target.validUntil = expires ? calendar.noon(of: end) : nil
        }
        target.remindsBeforeExpiry = reminds
        target.notes = notes.nonEmpty
        savePremium(on: target)
        files.apply(to: target.attachments, in: context, owner: .document(target))
        do {
            try target.validate()
            try target.premium?.validate()
            try context.save()
            dismiss()
        } catch {
            context.rollback()
            failure = PersistenceFailure(error)
        }
    }

    /// The premium as an insurance expense linked to the document, dated the
    /// day it starts. Cleared, the expense goes too.
    private func savePremium(on target: Document) {
        guard isInsurance else { return }
        let minor = NumberText.decimal(premium).map { Money.minor($0, currency: premiumCurrency) } ?? 0
        if minor > 0 {
            if let expense = target.premium {
                expense.amountMinor = minor
            } else {
                let expense = Expense(vehicle: vehicle, category: .insurance, amountMinor: minor,
                                      date: target.validFrom ?? .now)
                expense.document = target
                context.insert(expense)
            }
        } else if let expense = target.premium {
            context.delete(expense)
        }
    }
}
