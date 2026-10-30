import SwiftData
import SwiftUI

/// An expense in the odometer's sheet and keys (`NumberEntry`), full height:
/// iOS's own bar (Cancel, the title, Save), the amount alone in its card with
/// the last time this kind cost something, the details as labelled rows
/// (category, date, reading, note, receipt; category and date came down
/// from over the number on 2026-10-27), and the keys at the bottom. The
/// reading row turns the keys to the reading and back; blue says which one
/// they type. (2026-10-27: a walti-like version with white keys read as a
/// copy; three bare icons didn't say what they held.)
struct RecordEditor: View {
    let vehicle: Vehicle
    let record: VehicleRecord?
    let currency: String

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var writesNote: Bool
    @State private var kind: RecordKind
    @State private var amount: String
    @State private var odometer: String
    @State private var date: Date
    @State private var notes: String
    @State private var trip: Trip?
    @State private var files = PendingFiles()
    /// What the keypad types.
    @State private var typing: Field
    @State private var choosesDay = false
    @State private var shakes = 0
    @State private var saved = false
    @State private var failure: PersistenceFailure?

    private enum Field {
        case amount, odometer
    }

    /// `trip` when added from a trip; a new expense is otherwise put on the trip
    /// under way, in sight, where it can be taken off.
    init(vehicle: Vehicle, record: VehicleRecord? = nil, trip: Trip? = nil, currency: String) {
        self.vehicle = vehicle
        self.record = record
        self.currency = currency
        _kind = State(initialValue: record?.kind ?? .fuel)
        _amount = State(initialValue: record?.amount.map { Money.text($0, currency: currency) } ?? "")
        _odometer = State(initialValue: record?.odometer.map(String.init) ?? "")
        _date = State(initialValue: record?.date ?? .now)
        _notes = State(initialValue: record?.notes ?? "")
        _trip = State(initialValue: record == nil ? trip ?? vehicle.tripUnderWay : record?.trip)
        _typing = State(initialValue: record?.kind == .odometer ? .odometer : .amount)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    readout.entryCard(isActive: showsKeypad && (typing == .amount || kind == .odometer))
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
                       canDelete: !(typing == .amount ? amount : odometer).isEmpty,
                       onKey: type, onDelete: delete)
            }
            .navigationTitle(record == nil ? Text("New Expense") : Text("Edit Record"))
            .navigationBarTitleDisplayMode(.inline)
            .entryToolbar(canSave: canSave, save: save)
        }
        .entrySheet()
        .persistenceAlert($failure)
        .sensoryFeedback(.selection, trigger: amount + odometer)
        .sensoryFeedback(.error, trigger: shakes)
        .sensoryFeedback(.success, trigger: saved)
        .onChange(of: readingIsWrong) { _, wrong in
            if wrong { shakes += 1 }
        }
    }

    /// The system keyboard takes the bottom while the note is written, the
    /// calendar while a day is picked.
    private var showsKeypad: Bool { !choosesDay && !writesNote }

    // MARK: - What for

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
            EntryRow(systemImage: kind.systemImage, title: Text("Category")) {
                HStack(spacing: 4) {
                    Text(kind.title).foregroundStyle(Color.ink)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.inkMuted)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Category"))
        .accessibilityValue(Text(kind.title))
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
            if kind == .odometer {
                EntryNumber(text: (odometerValue ?? vehicle.odometer ?? 0).formatted(),
                            suffix: vehicle.distanceUnit.symbol, isPlaceholder: odometer.isEmpty,
                            isWrong: readingIsWrong)
                    .shakes(shakes)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("Odometer"))
                    .accessibilityValue(Text(verbatim: odometerValue.map(vehicle.distanceUnit.format) ?? ""))
                ReadingLine(vehicle: vehicle, reading: odometerValue ?? 0, date: date, excluding: record,
                            onCard: true)
            } else {
                EntryNumber(text: amount.isEmpty ? "0" : amountText, prefix: Money.symbol(currency),
                            isPlaceholder: amount.isEmpty)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("Amount"))
                    .accessibilityValue(Text(verbatim: amount.isEmpty ? "" : "\(Money.symbol(currency))\(amountText)"))
                Text(verbatim: lastTime ?? " ")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.numberMuted)
                    .lineLimit(1)
            }
        }
        .contentShape(.rect)
        // Back to the amount from the reading.
        .onTapGesture {
            guard kind != .odometer else { return }
            writesNote = false
            withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) { typing = .amount }
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: amount + odometer)
    }

    /// The typed amount grouped as it reads ("2.450,5"), its fraction kept as typed.
    private var amountText: String {
        let separator = NumberText.separator
        let parts = amount.components(separatedBy: separator)
        let whole = Int(parts[0]).map { $0.formatted() } ?? "0"
        return parts.count > 1 ? whole + separator + parts[1] : whole
    }

    /// What this kind cost the last time it had a cost.
    private var lastTime: String? {
        let last = vehicle.sortedRecords.first { $0.kind == kind && $0.id != record?.id && $0.amount != nil }
        guard let last, let amount = last.amount else { return nil }
        return String(localized: "Last time \(Money.format(amount, currency: currency))")
    }

    // MARK: - The details

    /// What for, when, a reading, a note, a receipt, each saying what it holds.
    private var details: some View {
        VStack(spacing: 0) {
            categoryMenu
            Hairline(leading: 56)
            DateRow(date: $date, choosesDay: $choosesDay)
            Hairline(leading: 56)
            if kind != .odometer {
                readingRow
                Hairline(leading: 56)
            }
            if !(vehicle.trips ?? []).isEmpty {
                tripMenu
                Hairline(leading: 56)
            }
            EntryRow(systemImage: "text.alignleft", title: Text("Note")) {
                TextField("Note", text: $notes, prompt: Text("Station, workshop, anything"))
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

    private var tripMenu: some View {
        Menu {
            Picker(selection: $trip) {
                Text("None").tag(Trip?.none)
                ForEach(vehicle.sortedTrips) { option in
                    Text(verbatim: option.displayTitle).tag(Trip?.some(option))
                }
            } label: {
                Text("Trip")
            }
        } label: {
            EntryRow(systemImage: "map", title: Text("Trip")) {
                HStack(spacing: 4) {
                    Text(verbatim: trip?.displayTitle ?? String(localized: "None"))
                        .foregroundStyle(trip == nil ? Color.inkMuted : Color.ink)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.inkMuted)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Trip"))
        .accessibilityValue(Text(verbatim: trip?.displayTitle ?? String(localized: "None")))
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
                    if let reading = odometerValue {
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
                    ReadingLine(vehicle: vehicle, reading: odometerValue ?? 0, date: date, excluding: record)
                        .font(.footnote.weight(.medium))
                }
            }
        }
        .buttonStyle(.plain)
        .shakes(shakes)
    }

    // MARK: - Typing

    private var fractionDigits: Int { Amount.fractionDigits(currency: currency) }

    private func type(_ key: Character) {
        switch typing {
        case .amount:
            let separator = NumberText.separator
            // A separator first reads as "0,".
            let typed = amount.isEmpty && !key.isWholeNumber ? "0" + String(key) : amount + String(key)
            let cleaned = NumberText.clean(typed, fractionDigits: fractionDigits)
            // No leading zero before more digits: "05" is 5.
            amount = cleaned.hasPrefix("0") && cleaned.count > 1 && !cleaned.hasPrefix("0" + separator)
                ? String(cleaned.dropFirst()) : cleaned
        case .odometer:
            guard key.isWholeNumber, odometer.count < OdometerEditor.maxDigits else { return }
            if odometer.isEmpty, key == "0" { return }
            odometer.append(key)
        }
    }

    private func delete() {
        switch typing {
        case .amount: if !amount.isEmpty { amount.removeLast() }
        case .odometer: if !odometer.isEmpty { odometer.removeLast() }
        }
    }

    // MARK: - The rule

    private var odometerValue: Int? { NumberText.positiveInt(odometer) }

    private var readingIsWrong: Bool {
        ReadingLine.isWrong(odometerValue ?? 0, vehicle: vehicle, on: date, excluding: record)
    }

    /// A bare reading needs its reading, and any reading must fit the car's
    /// others. The amount may stay blank: then what it cost isn't known.
    private var canSave: Bool {
        if let reading = odometerValue, !vehicle.readingFits(reading, on: date, excluding: record) { return false }
        return kind != .odometer || odometerValue != nil
    }

    private func save() {
        let target = record ?? VehicleRecord(vehicle: vehicle, kind: kind)
        if record == nil { context.insert(target) }
        let stored = Money.stored(amount, currency: currency)
        target.kind = kind
        target.date = date
        target.odometer = odometerValue
        target.amount = stored > 0 ? stored : nil
        target.notes = notes.nonEmpty
        target.trip = trip
        files.apply(to: target.attachments, in: context, owner: .record(target))
        do {
            try context.saveOrRollback()
            saved = true
            dismiss()
        } catch {
            failure = PersistenceFailure(error)
        }
    }
}
