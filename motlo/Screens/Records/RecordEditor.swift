import SwiftData
import SwiftUI

/// An expense in the odometer's plain sheet (`NumberEntry`): what it was for
/// and the day over the number ("Fuel ⌄ · Today ⌄"), the amount alone, the
/// last time this kind cost something, three small icons for a reading, a
/// note and a receipt, bare digits and Save. The reading icon turns the
/// keypad to the reading and back.
struct RecordEditor: View {
    let vehicle: Vehicle
    let record: VehicleRecord?
    let currency: String

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focused: Bool
    @State private var kind: RecordKind
    @State private var amount: String
    @State private var odometer: String
    @State private var date: Date
    @State private var notes: String
    @State private var files = PendingFiles()
    /// What the keypad types.
    @State private var typing: Field
    @State private var choosesDay = false
    @State private var editsNote = false
    @State private var shakes = 0
    @State private var saved = false
    @State private var failure: PersistenceFailure?

    private enum Field {
        case amount, odometer
    }

    private static let readoutHeight: CGFloat = 170
    private static let iconsHeight: CGFloat = 52

    init(vehicle: Vehicle, record: VehicleRecord? = nil, currency: String) {
        self.vehicle = vehicle
        self.record = record
        self.currency = currency
        _kind = State(initialValue: record?.kind ?? .fuel)
        _amount = State(initialValue: record?.amount.map { Money.text($0, currency: currency) } ?? "")
        _odometer = State(initialValue: record?.odometer.map(String.init) ?? "")
        _date = State(initialValue: record?.date ?? .now)
        _notes = State(initialValue: record?.notes ?? "")
        _typing = State(initialValue: record?.kind == .odometer ? .odometer : .amount)
    }

    var body: some View {
        VStack(spacing: 0) {
            EntryBar {
                categoryMenu
                Text(verbatim: "·").foregroundStyle(Color.inkMuted)
                DayButton(date: $date, choosesDay: $choosesDay)
            }
            if choosesDay {
                EntryCalendar(date: $date, choosesDay: $choosesDay)
                    .frame(height: Self.readoutHeight + Self.iconsHeight + Keypad.height)
            } else {
                readout.frame(height: Self.readoutHeight)
                icons.frame(height: Self.iconsHeight, alignment: .top)
                Keypad(separator: typing == .amount && fractionDigits > 0 ? NumberText.separator : nil,
                       canDelete: !(typing == .amount ? amount : odometer).isEmpty,
                       onKey: type, onDelete: delete)
            }
            EntrySaveButton(isEnabled: canSave, action: save).padding(.top, 12)
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 8)
        .entrySheet(height: 616)
        .persistenceAlert($failure)
        .sensoryFeedback(.selection, trigger: amount + odometer)
        .sensoryFeedback(.error, trigger: shakes)
        .sensoryFeedback(.success, trigger: saved)
        .onChange(of: readingIsWrong) { _, wrong in
            if wrong { shakes += 1 }
        }
        .alert("Note", isPresented: $editsNote) {
            TextField("Note", text: $notes, prompt: Text("Station, workshop, anything"))
            Button("Done") {}
        }
        // A hardware keyboard types too.
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(characters: .decimalDigits.union(CharacterSet(charactersIn: ".,"))) { press in
            press.characters.forEach { type($0.isWholeNumber ? $0 : Character(NumberText.separator)) }
            return .handled
        }
        .onKeyPress(.delete) {
            delete()
            return .handled
        }
        .onAppear { focused = true }
    }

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
            ContextLabel(text: String(localized: kind.title))
        }
        .accessibilityLabel(Text("Category"))
        .accessibilityValue(Text(kind.title))
    }

    /// A bare reading only when it already is one: new readings come from the
    /// Odometer sheet.
    private var kindChoices: [RecordKind] {
        record?.kind == .odometer ? RecordKind.allCases : RecordKind.costKinds
    }

    // MARK: - The number

    @ViewBuilder
    private var readout: some View {
        VStack(spacing: 14) {
            if typing == .odometer {
                EntryNumber(text: (odometerValue ?? vehicle.odometer ?? 0).formatted(),
                            suffix: vehicle.distanceUnit.symbol, isPlaceholder: odometer.isEmpty,
                            isWrong: readingIsWrong)
                    .shakes(shakes)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("Odometer"))
                    .accessibilityValue(Text(verbatim: odometerValue.map(vehicle.distanceUnit.format) ?? ""))
                ReadingLine(vehicle: vehicle, reading: odometerValue ?? 0, date: date, excluding: record)
            } else {
                EntryNumber(text: amount.isEmpty ? "0" : amountText, prefix: Money.symbol(currency),
                            isPlaceholder: amount.isEmpty)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("Amount"))
                    .accessibilityValue(Text(verbatim: amount.isEmpty ? "" : "\(Money.symbol(currency))\(amountText)"))
                Text(verbatim: lastTime ?? " ")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.inkMuted)
                    .lineLimit(1)
            }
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

    /// A reading, a note, a receipt: blue once each holds something, the
    /// reading ringed while the keypad types it.
    private var icons: some View {
        HStack(spacing: 16) {
            if kind != .odometer {
                Button {
                    withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) {
                        typing = typing == .odometer ? .amount : .odometer
                    }
                } label: {
                    DetailIcon(systemImage: "gauge.with.dots.needle.33percent", isFilled: odometerValue != nil,
                               isActive: typing == .odometer)
                }
                .accessibilityLabel(Text("Odometer"))
                .accessibilityValue(Text(verbatim: odometerValue.map(vehicle.distanceUnit.format) ?? ""))
            }
            Button { editsNote = true } label: {
                DetailIcon(systemImage: "pencil", isFilled: notes.nonEmpty != nil)
            }
            .accessibilityLabel(Text("Note"))
            .accessibilityValue(Text(verbatim: notes))
            FileAddMenu { files.added += $0 } label: {
                DetailIcon(systemImage: "paperclip", isFilled: fileCount > 0)
            }
            .accessibilityLabel(Text("Add File"))
        }
        .buttonStyle(.plain)
        .padding(.top, 4)
    }

    private var fileCount: Int {
        files.kept(record?.attachments).count + files.added.count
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

/// A detail as a small round icon: outlined while empty, blue once it holds
/// something, ringed in blue while it is being typed.
private struct DetailIcon: View {
    let systemImage: String
    let isFilled: Bool
    var isActive = false

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(isFilled && !isActive ? Color.white : isActive ? Color.brand : Color.inkMuted)
            .frame(width: 40, height: 40)
            .background(isFilled && !isActive ? Color.brand : Color.clear, in: .circle)
            .overlay {
                Circle().strokeBorder(isActive ? Color.brand : isFilled ? Color.clear : Color.hairline,
                                      lineWidth: isActive ? 1.5 : 1)
            }
            .contentShape(.circle)
    }
}
