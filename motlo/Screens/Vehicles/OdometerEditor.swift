import SwiftData
import SwiftUI

/// A new reading in a plain sheet over the Garage (`NumberEntry`): the day
/// over it, the number alone, one line of how far the car has gone, bare
/// digits and Save.
struct OdometerEditor: View {
    let vehicle: Vehicle

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focused: Bool
    @State private var reading = ""
    @State private var date = Date.now
    @State private var choosesDay = false
    /// Counts the times the number turned wrong, to shake it each time.
    @State private var shakes = 0
    @State private var saved = false
    @State private var failure: PersistenceFailure?

    /// 9,999,999: more than any car is driven, and still fits the width.
    static let maxDigits = 7
    private static let readoutHeight: CGFloat = 170

    var body: some View {
        VStack(spacing: 0) {
            EntryBar {
                DayButton(date: $date, choosesDay: $choosesDay)
            }
            // The calendar takes the number's place as well as the keypad's,
            // so the sheet keeps its height either way.
            if choosesDay {
                EntryCalendar(date: $date, choosesDay: $choosesDay)
                    .frame(height: Self.readoutHeight + Keypad.height)
            } else {
                VStack(spacing: 14) {
                    number
                    ReadingLine(vehicle: vehicle, reading: value, date: date)
                }
                .frame(height: Self.readoutHeight)
                Keypad(canDelete: !reading.isEmpty, onKey: type, onDelete: delete)
            }
            EntrySaveButton(isEnabled: fits, action: save).padding(.top, 12)
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 8)
        .entrySheet(height: 560)
        .persistenceAlert($failure)
        .sensoryFeedback(.selection, trigger: reading)
        .sensoryFeedback(.error, trigger: shakes)
        .sensoryFeedback(.success, trigger: saved)
        .onChange(of: isWrong) { _, wrong in
            if wrong { shakes += 1 }
        }
        // A hardware keyboard types too.
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(characters: .decimalDigits) { press in
            press.characters.forEach(type)
            return .handled
        }
        .onKeyPress(.delete) {
            delete()
            return .handled
        }
        .onAppear { focused = true }
    }

    /// Until something is typed, the last reading, faint, to type over.
    private var number: some View {
        EntryNumber(text: (reading.isEmpty ? vehicle.odometer ?? 0 : value).formatted(),
                    suffix: vehicle.distanceUnit.symbol, isPlaceholder: reading.isEmpty, isWrong: isWrong)
            .shakes(shakes)
            .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: reading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Odometer"))
            .accessibilityValue(Text(verbatim: reading.isEmpty ? "" : vehicle.distanceUnit.format(value)))
    }

    private func type(_ digit: Character) {
        guard digit.isWholeNumber, reading.count < Self.maxDigits else { return }
        // No leading zero: an odometer never reads "0123".
        if reading.isEmpty, digit == "0" { return }
        reading.append(digit)
    }

    private func delete() {
        if !reading.isEmpty { reading.removeLast() }
    }

    private var value: Int { NumberText.positiveInt(reading) ?? 0 }

    /// The same rule as every other reading: none on an earlier day higher,
    /// none on a later day lower. A day in the past can take a lower one.
    private var fits: Bool {
        value > 0 && vehicle.readingFits(value, on: date)
    }

    private var isWrong: Bool {
        ReadingLine.isWrong(value, vehicle: vehicle, on: date)
    }

    private func save() {
        let entry = VehicleRecord(vehicle: vehicle, kind: .odometer, date: date)
        entry.odometer = value
        context.insert(entry)
        do {
            try context.saveOrRollback()
            saved = true
            dismiss()
        } catch {
            failure = PersistenceFailure(error)
        }
    }
}
