import MotloKit
import SwiftData
import SwiftUI

/// Adding, editing or renewing a document, in the expense sheet's language
/// (`NumberEntry`): a card with the end and what is left of it, then labelled
/// rows in white groups. Its kind was picked from the add menu and is the
/// title, so the form never asks it again.
struct DocumentEditor: View {
    let vehicle: Vehicle
    let mode: DocumentDraft.Mode

    @Environment(\.modelContext) private var context
    @Environment(\.currency) private var currency
    @FocusState private var focus: Field?
    @State private var draft: DocumentDraft
    /// The draft as the form opened, to tell whether anything changed.
    @State private var opened: DocumentDraft
    @State private var files = PendingFiles()
    /// The date whose calendar is open, one at a time.
    @State private var openCalendar: DateField?
    @State private var failure: PersistenceFailure?

    private enum Field {
        case title, issuer, number, amount, odometer, notes
    }

    private enum DateField {
        case start, end
    }

    init(vehicle: Vehicle, mode: DocumentDraft.Mode) {
        self.vehicle = vehicle
        self.mode = mode
        let draft = DocumentDraft(mode: mode)
        _draft = State(initialValue: draft)
        _opened = State(initialValue: draft)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    DateCard(title: Text(kind.endTitle), date: draft.hasEnd ? draft.end : nil)
                    VStack(spacing: 0) {
                        textRow("Name", systemImage: "textformat", text: $draft.title, prompt: titlePrompt, field: .title)
                        if isInsurance {
                            Hairline(leading: 56)
                            textRow("Insurer", systemImage: "building.2", text: $draft.issuer, prompt: Text("Optional"),
                                    field: .issuer)
                        }
                        Hairline(leading: 56)
                        numberRow
                    }
                    .entryGroup()
                    if isInsurance { ContactFields(contacts: $draft.contacts) }
                    datesGroup
                    if draft.takesPayment { paymentGroup }
                    VStack(spacing: 0) {
                        textRow("Note", systemImage: "text.alignleft", text: $draft.notes, prompt: Text("Optional"),
                                field: .notes)
                        Hairline(leading: 56)
                        EntryFileRows(attachments: mode.document?.attachments, pending: $files)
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
            .keyboardDone(isShown: focus == .amount || focus == .odometer) { focus = nil }
        }
        .entrySheet()
        .persistenceAlert($failure)
    }

    private var kind: DocumentKind { draft.kind }

    private var isInsurance: Bool { kind == .insurance }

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
        EntryRow(systemImage: "number", title: Text(kind.numberTitle)) {
            TextField(kind.numberTitle, text: $draft.number, prompt: Text("Optional"))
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
                    DateRow(title: kind.startTitle, date: $draft.start,
                            choosesDay: isOpen(.start), range: .distantPast ... .distantFuture)
                    Hairline(leading: 56)
                    DateRow(title: kind.endTitle, date: $draft.pickedEnd,
                            choosesDay: isOpen(.end), range: draft.start ... .distantFuture)
                } else {
                    EntryRow(systemImage: "hourglass", title: Text("Expires")) {
                        Toggle("Expires", isOn: $draft.expires.animation()).labelsHidden().tint(Color.brand)
                    }
                    if draft.expires {
                        Hairline(leading: 56)
                        DateRow(title: kind.endTitle, date: $draft.end, choosesDay: isOpen(.end),
                                range: .distantPast ... .distantFuture)
                    }
                }
                // Nothing to remind about without an end.
                if draft.hasEnd {
                    Hairline(leading: 56)
                    EntryRow(systemImage: "bell", title: Text("Remind Me")) {
                        Toggle("Remind Me", isOn: $draft.reminds).labelsHidden().tint(Color.brand)
                    }
                }
            }
            .entryGroup()
            if draft.hasEnd { Text("30, 7 and 1 days before it ends, and on the day.").entryFooter() }
        }
    }

    private func isOpen(_ field: DateField) -> Binding<Bool> {
        Binding { openCalendar == field } set: { openCalendar = $0 ? field : nil }
    }

    /// What was paid for this period, written down as an ordinary expense.
    private var paymentGroup: some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(spacing: 0) {
                EntryRow(systemImage: "creditcard", title: Text(isInsurance ? "Premium" : "Amount")) {
                    HStack(spacing: 4) {
                        NumberField(title: isInsurance ? "Premium" : "Amount", text: $draft.amount,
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
                            NumberField(title: "Odometer", text: $draft.odometer, maxDigits: OdometerEditor.maxDigits,
                                        prompt: Text("Optional"))
                                .multilineTextAlignment(.trailing)
                                .focused($focus, equals: .odometer)
                            Text(verbatim: vehicle.distanceUnit.symbol).foregroundStyle(Color.inkMuted)
                        }
                    }
                }
            }
            .entryGroup()
            if !draft.readingFits(vehicle) {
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

    // MARK: - Save

    private var canSave: Bool { draft.canSave(for: vehicle) }

    /// Renewing writes even untouched: its dates were moved on as it opened.
    private var hasChanges: Bool { mode.isRenewing || draft != opened || !files.isEmpty }

    /// Asks the rule once more before writing, whatever the button showed.
    private func save() -> Bool {
        guard canSave else { return false }
        let target = draft.write(for: vehicle, currency: currency, in: context)
        files.apply(to: target.attachments, in: context, owner: .document(target))
        do {
            try context.saveOrRollback()
            return true
        } catch {
            failure = PersistenceFailure(error)
            return false
        }
    }
}

// MARK: - Contacts

/// Whom to call about a policy: each with a name and a number, added and
/// removed in place.
private struct ContactFields: View {
    @Binding var contacts: [ContactDraft]
    @FocusState private var focus: Field?

    private enum Field: Hashable {
        case name(UUID), phone(UUID)

        var isPhone: Bool {
            if case .phone = self { true } else { false }
        }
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
        .keyboardDone(isShown: focus?.isPhone == true) { focus = nil }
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
