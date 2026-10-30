import SwiftData
import SwiftUI

/// Adding, editing or renewing a document, in the expense sheet's language
/// (`NumberEntry`): a card with the end and what is left of it, then labelled
/// rows in white groups. Its kind was picked from the add menu and is the
/// title, so the form never asks it again.
struct DocumentEditor: View {
    enum Mode {
        case add, edit, renew
    }

    let vehicle: Vehicle
    let document: Document?
    let mode: Mode
    let kind: DocumentKind

    @Environment(\.modelContext) private var context
    @Environment(\.currency) private var currency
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
    @State private var contacts: [ContactDraft]
    /// The date whose calendar is open, one at a time.
    @State private var opened: DateField?
    @State private var failure: PersistenceFailure?
    /// The dates and switches as the form opened, to tell whether anything changed.
    private let initial: Initial

    private struct Initial {
        let start: Date, end: Date, expires: Bool, reminds: Bool
    }

    private enum Field {
        case title, issuer, number, amount, odometer, notes
    }

    private enum DateField {
        case start, end
    }

    init(vehicle: Vehicle, document: Document? = nil, kind: DocumentKind = .other, mode: Mode = .add) {
        self.vehicle = vehicle
        self.document = document
        self.mode = mode
        let renewing = mode == .renew
        let kind = document?.kind ?? kind
        self.kind = kind
        _title = State(initialValue: document?.title ?? "")
        _issuer = State(initialValue: document?.issuer ?? "")
        _number = State(initialValue: document?.number ?? "")
        // Renewed, the next period starts the day this one ends and runs a year.
        let start = (renewing ? document?.validUntil : document?.validFrom) ?? .now
        let setEnd = mode == .edit ? document?.validUntil : nil
        _start = State(initialValue: start)
        _expires = State(initialValue: renewing || document?.validUntil != nil)
        _end = State(initialValue: setEnd ?? Self.yearAfter(start))
        _endIsSet = State(initialValue: setEnd != nil)
        _reminds = State(initialValue: document?.remindsBeforeExpiry ?? kind.hasPeriod)
        initial = Initial(start: start, end: setEnd ?? Self.yearAfter(start),
                          expires: renewing || document?.validUntil != nil,
                          reminds: document?.remindsBeforeExpiry ?? kind.hasPeriod)
        _notes = State(initialValue: document?.notes ?? "")
        _contacts = State(initialValue: (document?.sortedContacts ?? []).map {
            ContactDraft(contact: $0, name: $0.name ?? "", phone: $0.phone)
        })
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    EndCard(kind: kind, end: hasEnd ? end : nil)
                    VStack(spacing: 0) {
                        textRow("Name", systemImage: "textformat", text: $title, prompt: titlePrompt, field: .title)
                        if isInsurance {
                            Hairline(leading: 56)
                            textRow("Insurer", systemImage: "building.2", text: $issuer, prompt: Text("Optional"),
                                    field: .issuer)
                        }
                        Hairline(leading: 56)
                        numberRow
                    }
                    .entryGroup()
                    if isInsurance { ContactFields(contacts: $contacts) }
                    datesGroup
                    // Once written, the expense is edited on its own screen.
                    if kind.hasPeriod, mode != .edit { paymentGroup }
                    VStack(spacing: 0) {
                        textRow("Note", systemImage: "text.alignleft", text: $notes, prompt: Text("Optional"),
                                field: .notes)
                        Hairline(leading: 56)
                        EntryFileRows(attachments: document?.attachments, pending: $files)
                    }
                    .entryGroup()
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .entryToolbar(canSave: canSave, hasChanges: hasChanges, save: save)
            .toolbar {
                // The number pads have no return key.
                ToolbarItemGroup(placement: .keyboard) {
                    if focus == .amount || focus == .odometer {
                        Spacer()
                        Button("Done") { focus = nil }
                    }
                }
            }
            // An end before the new start would be saved as a period of one day.
            .onChange(of: start) {
                if !endIsSet || end < start { end = Self.yearAfter(start) }
            }
        }
        .entrySheet()
        .persistenceAlert($failure)
    }

    // MARK: - Rows

    private func textRow(_ title: LocalizedStringKey, systemImage: String, text: Binding<String>, prompt: Text,
                         field: Field) -> some View {
        EntryRow(systemImage: systemImage, title: Text(title)) {
            TextField(title, text: text, prompt: prompt)
                .multilineTextAlignment(.trailing)
                .foregroundStyle(Color.ink)
                .focused($focus, equals: field)
        }
    }

    private var numberRow: some View {
        let title: LocalizedStringKey = isInsurance ? "Policy Number" : "Number"
        return EntryRow(systemImage: "number", title: Text(title)) {
            TextField(title, text: $number, prompt: Text("Optional"))
                .multilineTextAlignment(.trailing)
                .foregroundStyle(Color.ink)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .focused($focus, equals: .number)
        }
    }

    private var datesGroup: some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(spacing: 0) {
                if kind.hasPeriod {
                    DateRow(title: isInsurance ? "Starts" : "Inspection Date", date: $start,
                            choosesDay: isOpen(.start), range: .distantPast ... .distantFuture)
                    Hairline(leading: 56)
                    DateRow(title: isInsurance ? "Ends" : "Valid Until", date: endBinding,
                            choosesDay: isOpen(.end), range: start ... .distantFuture)
                } else {
                    EntryRow(systemImage: "hourglass", title: Text("Expires")) {
                        Toggle("Expires", isOn: $expires.animation()).labelsHidden().tint(Color.brand)
                    }
                    if expires {
                        Hairline(leading: 56)
                        DateRow(title: "Valid Until", date: $end, choosesDay: isOpen(.end),
                                range: .distantPast ... .distantFuture)
                    }
                }
                // Nothing to remind about without an end.
                if hasEnd {
                    Hairline(leading: 56)
                    EntryRow(systemImage: "bell", title: Text("Remind Me")) {
                        Toggle("Remind Me", isOn: $reminds).labelsHidden().tint(Color.brand)
                    }
                }
            }
            .entryGroup()
            if hasEnd { Text("30, 7 and 1 days before it ends, and on the day.").entryFooter() }
        }
    }

    private var hasEnd: Bool { kind.hasPeriod || expires }

    /// Only motlo's own kinds have a name without one.
    private var canSave: Bool {
        !(kind == .other && title.nonEmpty == nil) && readingFits && !contacts.lackNumber
    }

    private var hasChanges: Bool {
        let saved = document?.sortedContacts ?? []
        return mode == .renew || title != (document?.title ?? "") || issuer != (document?.issuer ?? "")
            || number != (document?.number ?? "") || notes != (document?.notes ?? "")
            || !amount.isEmpty || !odometer.isEmpty || !files.isEmpty
            || start != initial.start || end != initial.end || expires != initial.expires
            || reminds != initial.reminds
            || contacts.map(\.name) != saved.map { $0.name ?? "" } || contacts.map(\.phone) != saved.map(\.phone)
    }

    private func isOpen(_ field: DateField) -> Binding<Bool> {
        Binding { opened == field } set: { opened = $0 ? field : nil }
    }

    private var isInsurance: Bool { kind == .insurance }

    /// What was paid for this period, written down as an ordinary expense:
    /// not linked to the document, so each can change or go on its own.
    private var paymentGroup: some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(spacing: 0) {
                EntryRow(systemImage: "creditcard", title: Text(isInsurance ? "Premium" : "Amount")) {
                    HStack(spacing: 4) {
                        NumberField(title: isInsurance ? "Premium" : "Amount", text: $amount,
                                    fractionDigits: Amount.fractionDigits(currency: currency), prompt: Text("Optional"))
                            .multilineTextAlignment(.trailing)
                            .focused($focus, equals: .amount)
                        Text(verbatim: Money.symbol(currency)).foregroundStyle(Color.inkMuted)
                    }
                }
                if !isInsurance {
                    Hairline(leading: 56)
                    EntryRow(systemImage: "gauge.with.dots.needle.33percent", title: Text("Odometer")) {
                        HStack(spacing: 4) {
                            NumberField(title: "Odometer", text: $odometer, maxDigits: OdometerEditor.maxDigits,
                                        prompt: Text("Optional"))
                                .multilineTextAlignment(.trailing)
                                .focused($focus, equals: .odometer)
                            Text(verbatim: vehicle.distanceUnit.symbol).foregroundStyle(Color.inkMuted)
                        }
                    }
                }
            }
            .entryGroup()
            if !readingFits {
                // Inside the footer's style: the innermost colour wins.
                Text("This reading doesn't fit the readings before and after this day.")
                    .foregroundStyle(Color.overdue)
                    .entryFooter()
            } else if isInsurance {
                Text("The premium goes into the records as an insurance expense.").entryFooter()
            } else {
                Text("The cost and reading go into the records as an inspection.").entryFooter()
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

    /// Asks the rule once more before writing, whatever the button showed.
    private func save() -> Bool {
        guard canSave else { return false }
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
        if isInsurance { contacts.save(to: target, in: context) }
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
            return true
        } catch {
            failure = PersistenceFailure(error)
            return false
        }
    }
}

/// What a document is for: until when it holds, and how long that is from
/// today, on the entry sheets' tinted card as the amount and the reading are.
/// What is left stays muted: a close end is said in Coming Up.
private struct EndCard: View {
    let kind: DocumentKind
    /// Nil for one that doesn't expire.
    let end: Date?

    var body: some View {
        VStack(spacing: 8) {
            Text(kind == .insurance ? "Ends" : "Valid Until")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.numberMuted)
            Text(verbatim: end?.formatted(.dateTime.day().month(.wide).year()) ?? String(localized: "No end"))
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(Color.numberInk)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
            if let end {
                Text(verbatim: Due.remainingText(daysLeft: Due.daysLeft(until: end, now: .now), until: end))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.numberMuted)
            }
        }
        .accessibilityElement(children: .combine)
        .animation(.snappy(duration: 0.2), value: end)
        .entryCard(isActive: true)
    }
}

// MARK: - Contacts

/// A contact as it is typed; `contact` is the saved one it edits.
private struct ContactDraft: Identifiable {
    let id = UUID()
    var contact: Contact?
    var name = ""
    var phone = ""

    /// A number has digits; dashes or spaces alone can't be dialled.
    var isCallable: Bool { phone.contains(where: \.isNumber) }
}

extension [ContactDraft] {
    /// A name typed without a number can't be called; Save waits for one.
    fileprivate var lackNumber: Bool {
        contains { ($0.name.nonEmpty != nil || $0.phone.nonEmpty != nil) && !$0.isCallable }
    }

    /// Edits the saved contacts in place, adds the new ones, deletes the removed.
    fileprivate func save(to document: Document, in context: ModelContext) {
        let kept = filter(\.isCallable)
        for old in document.contacts ?? [] where !kept.contains(where: { $0.contact === old }) {
            context.delete(old)
        }
        for (position, draft) in kept.enumerated() {
            if let contact = draft.contact {
                contact.name = draft.name.nonEmpty
                contact.phone = draft.phone.trimmed
                contact.position = position
            } else {
                context.insert(Contact(name: draft.name.nonEmpty, phone: draft.phone.trimmed, position: position,
                                       document: document))
            }
        }
    }
}

/// Whom to call about a policy: each with a name and a number, added and
/// removed in place.
private struct ContactFields: View {
    @Binding var contacts: [ContactDraft]
    @FocusState private var focus: Field?

    private enum Field: Hashable {
        case name(UUID), phone(UUID)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(spacing: 0) {
                ForEach($contacts) { $draft in
                    row($draft)
                    Hairline(leading: 56)
                }
                Button {
                    let draft = ContactDraft()
                    withAnimation { contacts.append(draft) }
                    focus = .name(draft.id)
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 18))
                            .frame(width: 26)
                        Text("Add Contact")
                        Spacer()
                    }
                    .foregroundStyle(Color.brand)
                    .padding(.vertical, 14)
                    .padding(.horizontal, 16)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
            .entryGroup()
            if contacts.lackNumber {
                Text("Each contact needs a phone number.")
                    .foregroundStyle(Color.overdue)
                    .entryFooter()
            } else {
                Text("The agent, the claims or roadside line: tap a number on the policy to call it.").entryFooter()
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: contacts.count)
        .toolbar {
            // The phone pad has no return key.
            ToolbarItemGroup(placement: .keyboard) {
                if case .phone = focus {
                    Spacer()
                    Button("Done") { focus = nil }
                }
            }
        }
    }

    private func row(_ draft: Binding<ContactDraft>) -> some View {
        let id = draft.wrappedValue.id
        return HStack(spacing: 14) {
            Image(systemName: "phone")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Color.inkMuted)
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 10) {
                TextField("Name", text: draft.name, prompt: Text("Such as Agent, Roadside assistance"))
                    .focused($focus, equals: .name(id))
                    .submitLabel(.next)
                    .onSubmit { focus = .phone(id) }
                TextField("Phone", text: draft.phone, prompt: Text("Phone number"))
                    .keyboardType(.phonePad)
                    .textContentType(.telephoneNumber)
                    .focused($focus, equals: .phone(id))
            }
            .foregroundStyle(Color.ink)
            Button {
                withAnimation { contacts.removeAll { $0.id == id } }
            } label: {
                Image(systemName: "minus.circle.fill")
                    .font(.title3)
                    .foregroundStyle(Color.overdue)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Remove Contact"))
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
    }
}
