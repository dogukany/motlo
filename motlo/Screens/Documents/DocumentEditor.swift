import SwiftData
import SwiftUI

/// Adding, editing or renewing a document. Its kind was picked from the add
/// menu and is the form's title, so the form never asks it again.
struct DocumentEditor: View {
    enum Mode {
        case add, edit, renew
    }

    let vehicle: Vehicle
    let document: Document?
    let mode: Mode
    let kind: DocumentKind

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.currency) private var currency
    @Environment(AppRouter.self) private var router
    @FocusState private var focus: Field?
    @State private var title: String
    @State private var issuer: String
    @State private var number: String
    @State private var start: Date
    @State private var expires: Bool
    @State private var end: Date
    /// Once the end is set by hand, a new start no longer moves it.
    @State private var endIsSet: Bool
    @State private var amount = ""
    @State private var odometer = ""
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
        let kind = document?.kind ?? kind
        self.kind = kind
        _title = State(initialValue: document?.title ?? "")
        _issuer = State(initialValue: document?.issuer ?? "")
        _number = State(initialValue: document?.number ?? "")
        // Renewed, the next period starts the day this one ends and runs a year.
        let start = (renewing ? document?.validUntil : document?.validFrom) ?? .now
        let setEnd = self.mode == .edit ? document?.validUntil : nil
        _start = State(initialValue: start)
        _expires = State(initialValue: renewing || document?.validUntil != nil)
        _end = State(initialValue: setEnd ?? Self.yearAfter(start))
        _endIsSet = State(initialValue: setEnd != nil)
        _reminds = State(initialValue: document?.remindsBeforeExpiry ?? kind.hasPeriod)
        _notes = State(initialValue: document?.notes ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                if mode == .add, kind.hasPeriod { renewSection }
                Section {
                    FieldRow(title: "Name") {
                        TextField("Name", text: $title, prompt: titlePrompt)
                            .focused($focus, equals: .title)
                    }
                }
                Section {
                    if isInsurance {
                        FieldRow(title: "Insurer") {
                            TextField("Insurer", text: $issuer, prompt: Text("Optional"))
                                .focused($focus, equals: .issuer)
                        }
                    }
                    numberField
                }
                if kind.hasPeriod {
                    Section {
                        DatePicker(isInsurance ? "Starts" : "Inspection Date", selection: $start,
                                   displayedComponents: .date)
                        DatePicker(isInsurance ? "Ends" : "Valid Until", selection: endBinding, in: start...,
                                   displayedComponents: .date)
                    }
                    // Once written, the expense is edited on its own screen.
                    if mode != .edit { paymentSection }
                } else {
                    Section {
                        Toggle("Expires", isOn: $expires.animation())
                        if expires {
                            DatePicker("Valid Until", selection: $end, displayedComponents: .date)
                        }
                    }
                }
                // Nothing to remind about without an end.
                if kind.hasPeriod || expires {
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
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    // Only motlo's own kinds have a name without one.
                    Button("Save", action: save).disabled((kind == .other && title.nonEmpty == nil) || !readingFits)
                }
                // The number pads have no return key.
                ToolbarItemGroup(placement: .keyboard) {
                    if focus == .amount || focus == .odometer {
                        Spacer()
                        Button("Done") { focus = nil }
                    }
                }
            }
            .persistenceAlert($failure)
            .onChange(of: start) {
                if !endIsSet { end = Self.yearAfter(start) }
            }
        }
    }

    private var isInsurance: Bool { kind == .insurance }

    /// Renewing beats adding a second one beside it: the old one's end would
    /// otherwise come up as passed.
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
                if isInsurance {
                    Text("Renewing moves it on to its next period. Add a new one only for another policy.")
                } else {
                    Text("Renewing moves it on to its next period, instead of adding another beside it.")
                }
            }
        }
    }

    /// What was paid for this period, written down as an ordinary expense:
    /// not linked to the document, so each can change or go on its own.
    private var paymentSection: some View {
        Section {
            FieldRow(title: isInsurance ? "Premium" : "Amount", suffix: Money.symbol(currency)) {
                NumberField(title: isInsurance ? "Premium" : "Amount", text: $amount,
                            fractionDigits: Amount.fractionDigits(currency: currency), prompt: Text("Optional"))
                    .focused($focus, equals: .amount)
            }
            if !isInsurance {
                FieldRow(title: "Odometer", suffix: vehicle.distanceUnit.symbol) {
                    NumberField(title: "Odometer", text: $odometer, prompt: Text("Optional"))
                        .focused($focus, equals: .odometer)
                }
            }
        } footer: {
            if !readingFits {
                Text("This reading doesn't fit the readings before and after this day.")
                    .foregroundStyle(Color.overdue)
            } else if isInsurance {
                Text("The premium goes into the records as an insurance expense.")
            } else {
                Text("The cost and reading go into the records as an inspection.")
            }
        }
    }

    /// The day the expense is written on: the period's start, or today if it starts later.
    private var paidOn: Date { min(start, .now) }

    private var readingFits: Bool {
        guard mode != .edit, let reading = NumberText.positiveInt(odometer) else { return true }
        return vehicle.readingFits(reading, on: paidOn)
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

    private func save() {
        let target = document ?? Document(kind: kind, vehicle: vehicle)
        if document == nil { context.insert(target) }
        target.title = title.nonEmpty
        target.issuer = issuer.nonEmpty
        target.number = number.nonEmpty
        if kind.hasPeriod {
            target.validFrom = start
            target.validUntil = max(end, start)
        } else {
            target.validFrom = nil
            target.validUntil = expires ? end : nil
        }
        target.remindsBeforeExpiry = reminds
        target.notes = notes.nonEmpty
        files.apply(to: target.attachments, in: context, owner: .document(target))
        let paid = Money.stored(amount, currency: currency)
        let reading = isInsurance ? nil : NumberText.positiveInt(odometer)
        if kind.hasPeriod, mode != .edit, paid > 0 || reading != nil {
            let expense = VehicleRecord(vehicle: vehicle, kind: isInsurance ? .insurance : .inspection, date: paidOn)
            expense.amount = paid > 0 ? paid : nil
            expense.odometer = reading
            expense.notes = title.nonEmpty
            context.insert(expense)
        }
        do {
            try context.saveOrRollback()
            dismiss()
        } catch {
            failure = PersistenceFailure(error)
        }
    }
}
