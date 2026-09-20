//
//  RecordEditor.swift
//  motlo
//
//  Logging what happened. One form for every kind of record, because they are
//  one kind of thing: a fill-up, a service and a policy are all VehicleRecords.
//  What differs is only what each one asks for — litres, a workshop, a period —
//  and those differences are gathered under "What each kind asks for" rather
//  than scattered through the form. Obligations offer to move their reminder to
//  the new date, which is how a renewal is normally entered.
//

import MotloData
import MotloDomain
import QuickLook
import SwiftData
import SwiftUI

struct RecordEditor: View {
    let vehicle: Vehicle
    let kind: RecordKind
    /// nil when adding.
    var record: VehicleRecord?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Distance private var unit

    // What happened, and when.
    @State private var date = Date.now
    @State private var validUntil = Date.now
    @State private var coverage = InsuranceCoverage.liability
    @State private var category = ExpenseCategory.parking

    // What it involved.
    @State private var mileage: Int?
    @State private var amount: Decimal?
    @State private var quantity: Decimal?
    @State private var isFullTank = true
    @State private var provider = ""
    @State private var notes = ""

    // Paperwork, and the obligation's reminder.
    @State private var remindMe = true
    @State private var newDocuments: [ImportedDocument] = []

    // The sheet itself, not part of the record.
    @State private var source: DocumentSource?
    @State private var preview: URL?
    @State private var loaded = false
    @State private var confirmingDelete = false
    @FocusState private var focus: Field?

    private enum Field { case mileage, amount, quantity, provider, notes }

    /// Amounts are entered in the currency the record already has, or the one
    /// the vehicle spends in.
    private var currency: String { record?.currencyCode ?? vehicle.currencyCode }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            Form {
                whenSection
                detailsSection
                if kind.isObligation { reminderSection }
                documentsSection
                notesSection
                if record != nil { deleteSection }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(Text(kind.title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(!canSave)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focus = nil }
                }
            }
            .confirmationDialog("Delete this record?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                Button("Delete Record", role: .destructive, action: delete)
            }
            .documentImporter($source) { newDocuments.append($0) }
            .quickLookPreview($preview)
            .onAppear(perform: load)
        }
    }

    // MARK: - What each kind asks for
    //
    // Four short answers, kept side by side: reading them together tells you the
    // whole shape of a fill-up or a policy without hunting through the form.

    /// Mileage belongs to whatever was read off the car, not off a piece of paper.
    private var showsMileage: Bool {
        switch kind {
        case .maintenance, .repair, .inspection, .fuel, .other: true
        case .insurance, .tax, .expense: false
        }
    }

    /// What the money is called for this kind.
    private var amountLabel: LocalizedStringKey {
        switch kind {
        case .insurance: "Premium"
        case .maintenance, .repair: "Cost"
        default: "Amount"
        }
    }

    /// Who was paid, when there is someone worth naming.
    private var providerPrompt: LocalizedStringResource? {
        switch kind {
        case .insurance: "Insurer"
        case .inspection, .fuel: "Station"
        case .maintenance, .repair: "Workshop"
        case .expense: "Place"
        case .tax, .other: nil
        }
    }

    /// An obligation needs a period that runs forwards; anything whose only point
    /// is the money needs the money.
    private var canSave: Bool {
        switch kind {
        case .insurance, .inspection, .tax: validUntil > date && (!kind.needsAmount || (amount ?? 0) > 0)
        case .fuel, .expense: (amount ?? 0) > 0
        case .maintenance, .repair, .other: true
        }
    }

    // MARK: - When

    /// The dates, and the one choice that decides what the dates mean.
    private var whenSection: some View {
        Section {
            switch kind {
            case .insurance:
                Picker("Type", selection: $coverage) {
                    ForEach(InsuranceCoverage.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                DatePicker("Starts", selection: $date, displayedComponents: .date)
                DatePicker("Ends", selection: $validUntil, in: date..., displayedComponents: .date)
            case .inspection:
                DatePicker("Inspected on", selection: $date, in: ...Date.now, displayedComponents: .date)
                DatePicker("Valid until", selection: $validUntil, in: date..., displayedComponents: .date)
            case .tax:
                DatePicker("Paid on", selection: $date, in: ...Date.now, displayedComponents: .date)
                DatePicker("Next payment", selection: $validUntil, in: date..., displayedComponents: .date)
            case .expense:
                Picker("Category", selection: $category) {
                    ForEach(ExpenseCategory.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
            case .maintenance, .repair, .fuel, .other:
                DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
            }
        }
    }

    // MARK: - Details

    private var detailsSection: some View {
        Section {
            if showsMileage {
                FieldRow(title: "Mileage", suffix: unit.symbol) {
                    TextField("Optional", value: $mileage, format: .number)
                        .keyboardType(.numberPad)
                        .focused($focus, equals: .mileage)
                }
            }
            if kind == .fuel {
                FieldRow(title: vehicle.fuel?.isElectric == true ? "Energy" : "Quantity", suffix: quantityUnit) {
                    TextField("Optional", value: $quantity, format: .number.precision(.fractionLength(0...2)))
                        .keyboardType(.decimalPad)
                        .focused($focus, equals: .quantity)
                }
            }
            FieldRow(title: amountLabel, suffix: Money.symbol(currency)) {
                TextField(kind.needsAmount ? "Required" : "Optional", value: $amount,
                          format: .number.precision(.fractionLength(0...2)))
                    .keyboardType(.decimalPad)
                    .focused($focus, equals: .amount)
            }
            if kind == .fuel {
                Toggle("Filled the tank", isOn: $isFullTank)
            }
            if let providerPrompt {
                TextField(String(localized: providerPrompt), text: $provider)
                    .focused($focus, equals: .provider)
            }
        } footer: {
            if let unitPrice {
                Text("\(unitPrice) per \(quantityUnit)")
            }
        }
    }

    /// Litres, or kilowatt-hours for an electric car.
    private var quantityUnit: String {
        String(localized: (vehicle.fuel ?? .petrol).quantityUnit)
    }

    /// What a litre cost, once both numbers are there.
    private var unitPrice: String? {
        guard kind == .fuel, let amount, let quantity, quantity > 0 else { return nil }
        return Money.format(Money.minor(amount / quantity, currency: currency), currency: currency, showsFraction: true)
    }

    // MARK: - Reminder

    /// Only obligations reach here, and only they can be renewed.
    private var reminderSection: some View {
        Section {
            Toggle(isOn: $remindMe) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Remind me")
                    Text(reminderCaption)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var reminderCaption: String {
        let title = String(localized: kind == .insurance ? coverage.title : kind.title)
        return String(localized: "\(title) on \(validUntil.short)")
    }

    // MARK: - Documents

    private var documentsSection: some View {
        Section("Documents") {
            ForEach((record?.documents ?? []).sorted { $0.createdAt < $1.createdAt }) { document in
                Button { preview = document.previewURL() } label: {
                    DocumentRow(title: document.displayTitle, data: document.data, isPDF: document.isPDF)
                }
                .foregroundStyle(.primary)
            }
            ForEach(newDocuments) { document in
                Button { preview = previewFile(for: document) } label: {
                    DocumentRow(title: newDocumentTitle, data: document.data, isPDF: document.isPDF)
                }
                .foregroundStyle(.primary)
            }
            .onDelete { newDocuments.remove(atOffsets: $0) }
            AddDocumentMenu(source: $source) {
                Label("Add Document", systemImage: "plus")
            }
        }
    }

    /// A document added here is named after the kind of record it belongs to:
    /// what you attach to a policy is a policy.
    private var newDocumentTitle: String { String(localized: kind.documentKind.title) }

    private func previewFile(for document: ImportedDocument) -> URL? {
        Documents.file(document.data, named: newDocumentTitle, extension: document.isPDF ? "pdf" : "jpg")
    }

    // MARK: - Notes and deleting

    private var notesSection: some View {
        Section {
            TextField("Notes", text: $notes, axis: .vertical)
                .lineLimit(1...5)
                .focused($focus, equals: .notes)
        }
    }

    private var deleteSection: some View {
        Section {
            Button("Delete Record", role: .destructive) { confirmingDelete = true }
        }
    }

    // MARK: - Loading

    private func load() {
        guard !loaded else { return }
        loaded = true
        guard let record else { return prefill() }
        date = record.date
        validUntil = record.validUntil ?? record.date
        coverage = record.coverage ?? .liability
        category = record.expenseCategory ?? .parking
        mileage = record.mileage.map { unit.value(kilometers: $0) }
        amount = record.amountMinor.map { Money.decimal($0, currency: currency) }
        quantity = record.quantity
        isFullTank = record.isFullTank
        provider = record.providerName ?? ""
        notes = record.notes ?? ""
        // Editing an old record must not silently move a reminder that is already
        // where the owner wants it.
        remindMe = false
    }

    /// Sensible starting values; the owner corrects them.
    private func prefill() {
        let period = vehicle.lastValidityPeriod(for: kind) ?? 365
        validUntil = Calendar.current.date(byAdding: .day, value: period, to: date) ?? date
        if showsMileage { mileage = vehicle.odometerHistory.projected(now: .now).map { unit.value(kilometers: $0) } }
        if kind == .insurance, let open = vehicle.openReminders.first(where: { $0.kind == .insurance }) {
            coverage = open.coverage ?? .liability
        }
    }

    // MARK: - Saving

    private func save() {
        let target = record ?? VehicleRecord(kindRaw: kind.rawValue, date: date, vehicle: vehicle)
        if record == nil { context.insert(target) }
        target.date = date
        target.kind = kind
        target.currencyCode = currency
        // Whatever this kind does not ask for is cleared, so a record never keeps
        // a value from a kind it is not.
        target.validUntil = kind.isObligation ? validUntil : nil
        target.coverage = kind == .insurance ? coverage : nil
        target.expenseCategory = kind == .expense ? category : nil
        target.amountMinor = amount.map { Money.minor($0, currency: currency) }
        target.quantity = kind == .fuel ? quantity : nil
        target.isFullTank = kind == .fuel && isFullTank
        target.providerName = provider.trimmed.nilIfEmpty
        target.notes = notes.trimmed.nilIfEmpty
        target.setMileage(showsMileage ? mileage.map { unit.kilometers(from: $0) } : nil, in: context)
        saveDocuments(to: target)
        if kind.isObligation, remindMe { updateReminder() }
        dismiss()
    }

    private func saveDocuments(to target: VehicleRecord) {
        for document in newDocuments {
            let stored = VehicleDocument(kindRaw: kind.documentKind.rawValue, data: document.data,
                                         vehicle: vehicle, record: target)
            stored.contentTypeRaw = document.isPDF ? "pdf" : "jpeg"
            context.insert(stored)
        }
    }

    /// One reminder per obligation: the one already there moves to the new date
    /// instead of a second one appearing beside it.
    private func updateReminder() {
        let subject = kind == .insurance ? coverage : nil
        if let existing = (vehicle.reminders ?? []).first(where: { $0.matches(kind: kind, coverage: subject) }) {
            existing.renew(until: validUntil)
            return
        }
        guard let reminderKind = ReminderKind(rawValue: kind.rawValue) else { return }
        let reminder = VehicleReminder(kindRaw: reminderKind.rawValue, vehicle: vehicle)
        reminder.coverage = subject
        reminder.dueDate = validUntil
        context.insert(reminder)
    }

    private func delete() {
        if let record { context.delete(record) }
        dismiss()
    }
}

extension RecordKind {
    /// What a document added to this kind of record usually is.
    var documentKind: DocumentKind {
        switch self {
        case .insurance: .insurancePolicy
        case .inspection: .inspectionReport
        case .maintenance, .repair, .expense, .fuel: .invoice
        case .tax, .other: .other
        }
    }
}
