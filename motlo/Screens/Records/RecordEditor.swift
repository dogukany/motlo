import SwiftData
import SwiftUI

/// An expense in the odometer's sheet and keys (`NumberEntry`): the amount
/// alone in its card, the details as labelled rows, the keys at the bottom.
/// The reading row turns the keys to the reading and back; blue says which
/// one they type.
struct RecordEditor: View {
    let vehicle: Vehicle
    let record: VehicleRecord?
    let currency: String

    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var writesNote: Bool
    @State private var draft: RecordDraft
    @State private var files = PendingFiles()
    /// What the keypad types.
    @State private var typing: Field
    @State private var choosesDay = false
    @State private var failure: PersistenceFailure?

    private enum Field {
        case amount, odometer
    }

    init(vehicle: Vehicle, record: VehicleRecord? = nil, currency: String) {
        self.vehicle = vehicle
        self.record = record
        self.currency = currency
        _draft = State(initialValue: RecordDraft(record: record, currency: currency))
        _typing = State(initialValue: record?.kind == .odometer ? .odometer : .amount)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    readout.entryCard(isActive: showsKeypad && (typing == .amount || draft.kind == .odometer))
                    details
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: typing == .amount)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .entryKeypad(isShown: showsKeypad) {
                Keypad(separator: typing == .amount && fractionDigits > 0 ? NumberText.separator : nil,
                       canDelete: !(typing == .amount ? draft.amount : draft.odometer).isEmpty,
                       onKey: type, onDelete: delete)
            }
            .navigationTitle(record == nil ? Text("New Expense") : Text("Edit Record"))
            .navigationBarTitleDisplayMode(.inline)
            .entryToolbar(canSave: canSave, hasChanges: draft.hasChanges || !files.isEmpty, save: save)
            // A reading has no amount: the keys go back to the reading.
            .onChange(of: draft.kind) {
                if draft.kind == .odometer { typing = .odometer }
            }
            // The calendar, not the keyboard, opens under the date.
            .onChange(of: choosesDay) {
                if choosesDay { writesNote = false }
            }
        }
        .entrySheet()
        .persistenceAlert($failure)
        .sensoryFeedback(.selection, trigger: draft.amount + draft.odometer)
        .sensoryFeedback(.selection, trigger: draft.kind)
    }

    /// The system keyboard takes the bottom while the note is written, the
    /// calendar while a day is picked.
    private var showsKeypad: Bool { !choosesDay && !writesNote }

    // MARK: - What for

    private var categoryMenu: some View {
        Menu {
            Picker(selection: $draft.kind) {
                ForEach(kindChoices, id: \.self) { option in
                    Label { Text(option.title) } icon: { Image(systemName: option.systemImage) }
                        .tag(option)
                }
            } label: {
                Text("Category")
            }
        } label: {
            EntryRow(systemImage: draft.kind.systemImage, title: Text("Category")) {
                HStack(spacing: 4) {
                    Text(draft.kind.title).foregroundStyle(Color.ink)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.inkMuted)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Category"))
        .accessibilityValue(Text(draft.kind.title))
    }

    /// A bare reading only when it already is one: new readings come from the
    /// Odometer sheet.
    private var kindChoices: [RecordKind] {
        record?.kind == .odometer ? RecordKind.allCases : RecordKind.costKinds
    }

    // MARK: - The number

    /// The amount; for a bare reading, the reading itself.
    @ViewBuilder
    private var readout: some View {
        VStack(spacing: 12) {
            if draft.kind == .odometer {
                ReadingNumber(vehicle: vehicle, reading: draft.reading, isWrong: readingIsWrong)
                ReadingLine(vehicle: vehicle, reading: draft.reading, date: draft.date, excluding: record,
                            isWrong: readingIsWrong, onCard: true)
            } else {
                let amount = draft.amount.isEmpty ? nil : NumberText.grouped(draft.amount)
                EntryNumber(text: amount ?? "0", prefix: Money.symbol(currency), isPlaceholder: amount == nil)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("Amount"))
                    .accessibilityValue(Text(verbatim: amount.map { Money.symbol(currency) + $0 } ?? ""))
                Text(verbatim: lastTime ?? " ")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.numberMuted)
                    .lineLimit(1)
            }
        }
        .contentShape(.rect)
        // Back to the amount from the reading.
        .onTapGesture {
            guard draft.kind != .odometer else { return }
            writesNote = false
            withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) { typing = .amount }
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: draft.amount + draft.odometer)
    }

    private var lastTime: String? {
        vehicle.lastAmount(of: draft.kind, excluding: record)
            .map { String(localized: "Last time \(Money.format($0, currency: currency))") }
    }

    // MARK: - The details

    /// What for, when, a reading, a note, a receipt, each saying what it holds.
    private var details: some View {
        VStack(spacing: 0) {
            categoryMenu
            Hairline(leading: 56)
            DateRow(date: $draft.date, choosesDay: $choosesDay)
            Hairline(leading: 56)
            if draft.kind != .odometer {
                readingRow
                Hairline(leading: 56)
            }
            EntryRow(systemImage: "text.alignleft", title: Text("Note")) {
                TextField("Note", text: $draft.notes, prompt: Text("Station, workshop, anything"))
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(Color.ink)
                    .focused($writesNote)
                    .submitLabel(.done)
                    .onSubmit { writesNote = false }
            }
            Hairline(leading: 56)
            EntryFileRows(title: "Receipt", attachments: record?.attachments, pending: $files)
        }
        .entryGroup()
    }

    /// While the keypad types it, the row turns blue, shows the caret and,
    /// under it, how far the car has gone or which way the reading is off.
    private var readingRow: some View {
        let isTyping = typing == .odometer
        return Button {
            writesNote = false
            withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) { typing = isTyping ? .amount : .odometer }
        } label: {
            EntryRow(systemImage: "gauge.with.dots.needle.33percent", title: Text("Odometer"), isActive: isTyping) {
                HStack(spacing: 2) {
                    if let reading = draft.reading {
                        Text(verbatim: vehicle.distanceUnit.format(reading))
                            .foregroundStyle(readingIsWrong ? Color.overdue : isTyping ? Color.brand : Color.ink)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                    } else {
                        Text(isTyping ? "Type the reading" : "Add")
                            .foregroundStyle(isTyping ? Color.inkMuted : Color.brand)
                    }
                    if isTyping { EntryCaret(height: 20) }
                }
            } below: {
                if isTyping {
                    ReadingLine(vehicle: vehicle, reading: draft.reading, date: draft.date, excluding: record,
                                isWrong: readingIsWrong)
                        .font(.footnote.weight(.medium))
                }
            }
        }
        .buttonStyle(.plain)
        .shakesWhenWrong(readingIsWrong)
    }

    // MARK: - Typing

    private var fractionDigits: Int { Amount.fractionDigits(currency: currency) }

    private func type(_ key: Character) {
        switch typing {
        case .amount:
            draft.amount = NumberText.appending(key, to: draft.amount, fractionDigits: fractionDigits)
        case .odometer:
            draft.odometer = NumberText.appendingDigit(key, to: draft.odometer, maxDigits: OdometerEditor.maxDigits)
        }
    }

    private func delete() {
        switch typing {
        case .amount: if !draft.amount.isEmpty { draft.amount.removeLast() }
        case .odometer: if !draft.odometer.isEmpty { draft.odometer.removeLast() }
        }
    }

    // MARK: - The rule

    private var readingIsWrong: Bool {
        vehicle.readingIsWrong(draft.reading, on: draft.date, excluding: record, isTyping: typing == .odometer)
    }

    private var canSave: Bool { draft.canSave(for: vehicle, addsFiles: !files.isEmpty) }

    /// Asks the rule once more before writing, whatever the button showed.
    private func save() -> Bool {
        guard canSave else { return false }
        let target = draft.write(for: vehicle, in: context)
        files.apply(to: target.attachments, in: context, owner: .record(target))
        do {
            try context.saveOrRollback()
            return true
        } catch {
            failure = PersistenceFailure(error)
            return false
        }
    }
}
