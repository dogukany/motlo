import SwiftData
import SwiftUI

struct RecordEditor: View {
    let vehicle: Vehicle
    let record: VehicleRecord?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.currency) private var currency
    @FocusState private var focus: Field?
    @State private var amount: String
    @State private var kind: RecordKind
    @State private var date: Date
    @State private var odometer: String
    @State private var notes: String
    @State private var files = PendingFiles()
    @State private var failure: PersistenceFailure?

    private enum Field {
        case amount, odometer, notes
    }

    init(vehicle: Vehicle, record: VehicleRecord? = nil, currency: String) {
        self.vehicle = vehicle
        self.record = record
        _kind = State(initialValue: record?.kind ?? .fuel)
        _amount = State(initialValue: record?.amount.map { Money.text($0, currency: currency) } ?? "")
        _odometer = State(initialValue: record?.odometer.map(String.init) ?? "")
        _date = State(initialValue: record?.date ?? .now)
        _notes = State(initialValue: record?.notes ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                amountSection
                Section {
                    DatePicker(selection: $date, in: ...Date.now, displayedComponents: .date) {
                        HStack(spacing: 12) {
                            FieldIcon(systemName: "calendar")
                            Text("Date")
                        }
                    }
                    FieldRow(title: "Odometer", systemImage: "gauge.with.dots.needle.33percent",
                             suffix: vehicle.distanceUnit.symbol) {
                        NumberField(title: "Odometer", text: $odometer, prompt: Text("Optional"))
                            .focused($focus, equals: .odometer)
                    }
                    HStack(spacing: 12) {
                        FieldIcon(systemName: "text.alignleft")
                        TextField("Note", text: $notes, prompt: Text("Station, workshop, anything"), axis: .vertical)
                            .lineLimit(1...4)
                            .focused($focus, equals: .notes)
                    }
                } footer: {
                    if !readingFits {
                        Text("This reading doesn't fit the readings before and after this day.")
                            .foregroundStyle(Color.overdue)
                    } else if let current = vehicle.odometer {
                        Text("Last reading \(vehicle.distanceUnit.format(current))")
                    }
                }
                PendingFilesSection(attachments: record?.attachments, pending: $files)
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(record == nil ? Text("New Expense") : Text("Edit Record"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .persistenceAlert($failure)
            .onAppear {
                if record == nil { focus = .amount }
            }
        }
    }

    /// A bare reading needs its reading, and any reading must fit the car's others.
    private var canSave: Bool {
        readingFits && (kind != .odometer || NumberText.positiveInt(odometer) != nil)
    }

    private var readingFits: Bool {
        guard let reading = NumberText.positiveInt(odometer) else { return true }
        return vehicle.readingFits(reading, on: date, excluding: record)
    }

    /// A bare reading only when it already is one: new readings come from the Odometer form.
    private var kindChoices: [RecordKind] {
        kind == .odometer ? RecordKind.allCases : RecordKind.costKinds
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel", role: .cancel) { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
            Button("Save", action: save)
                .disabled(!canSave)
        }
        // The number pads have no return key.
        ToolbarItemGroup(placement: .keyboard) {
            if focus == .amount || focus == .odometer {
                Spacer()
                Button("Done") { focus = nil }
            }
        }
    }

    /// The amount alone in the middle, on the canvas rather than in a row,
    /// with what it was spent on right under it. Blank means not known.
    private var amountSection: some View {
        Section {
            VStack(spacing: 14) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(verbatim: Money.symbol(currency))
                        .font(.title.weight(.semibold))
                        .foregroundStyle(.tertiary)
                    NumberField(title: "Amount", text: $amount, fractionDigits: Amount.fractionDigits(currency: currency),
                                prompt: Text(verbatim: "0"))
                        .font(.system(size: amountSize, weight: .semibold))
                        .monospacedDigit()
                        // As wide as what is typed, so the symbol stays beside it in the middle.
                        .fixedSize()
                        .focused($focus, equals: .amount)
                }
                .frame(maxWidth: .infinity)
                .contentShape(.rect)
                .onTapGesture { focus = .amount }

                categoryMenu

                if let lastTime {
                    Text(verbatim: lastTime)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 8)
            .listRowBackground(Color.clear)
        }
    }

    /// Smaller as it grows, so a long amount still fits the width.
    private var amountSize: CGFloat {
        switch amount.count {
        case ..<7: 52
        case ..<10: 44
        default: 34
        }
    }

    private var categoryMenu: some View {
        Menu {
            Picker(selection: $kind) {
                ForEach(kindChoices, id: \.self) { option in
                    Label { Text(option.title) } icon: { Image(systemName: option.systemImage) }
                        .tag(option)
                }
            } label: {
                Text("Category")
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: kind.systemImage)
                Text(kind.title)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Color.surface, in: .capsule)
        }
        .accessibilityLabel(Text("Category"))
        .accessibilityValue(Text(kind.title))
    }

    /// What this kind cost the last time it had a cost.
    private var lastTime: String? {
        let last = vehicle.sortedRecords.first { $0.kind == kind && $0.id != record?.id && $0.amount != nil }
        guard let last, let amount = last.amount else { return nil }
        let paid = "\(Money.format(amount, currency: currency)) · \(last.date.short)"
        return String(localized: "Last time \(paid)")
    }

    private func save() {
        let target = record ?? VehicleRecord(vehicle: vehicle, kind: kind)
        if record == nil { context.insert(target) }
        let stored = Money.stored(amount, currency: currency)
        target.kind = kind
        target.date = date
        target.odometer = NumberText.positiveInt(odometer)
        target.amount = stored > 0 ? stored : nil
        target.notes = notes.nonEmpty
        files.apply(to: target.attachments, in: context, owner: .record(target))
        do {
            try context.saveOrRollback()
            dismiss()
        } catch {
            failure = PersistenceFailure(error)
        }
    }
}
