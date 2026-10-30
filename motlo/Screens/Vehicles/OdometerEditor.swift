import SwiftData
import SwiftUI

/// A new reading in a short sheet over the Garage (`NumberEntry`): iOS's
/// own bar (Cancel, "Odometer", Save), the number alone in its card with one
/// line of how far the car has gone, the date as a row, and the keys.
struct OdometerEditor: View {
    let vehicle: Vehicle

    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var reading = ""
    @State private var date = Date.now
    @State private var choosesDay = false
    /// Counts the times the number turned wrong, to shake it each time.
    @State private var shakes = 0
    @State private var failure: PersistenceFailure?

    /// 9,999,999: more than any car is driven, and still fits the width.
    static let maxDigits = 7

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    VStack(spacing: 12) {
                        number
                        ReadingLine(vehicle: vehicle, reading: value, date: date, onCard: true)
                    }
                    .entryCard(isActive: !choosesDay)
                    DateRow(date: $date, choosesDay: $choosesDay).entryGroup()
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }
            .scrollBounceBehavior(.basedOnSize)
            .entryKeypad(isShown: !choosesDay) {
                Keypad(canDelete: !reading.isEmpty, onKey: type, onDelete: delete)
            }
            .navigationTitle("Odometer")
            .navigationBarTitleDisplayMode(.inline)
            .entryToolbar(canSave: fits, hasChanges: !reading.isEmpty, save: save)
        }
        .entrySheet(height: 580)
        .persistenceAlert($failure)
        .sensoryFeedback(.selection, trigger: reading)
        .sensoryFeedback(.error, trigger: shakes)
        .onChange(of: isWrong) { _, wrong in
            if wrong { shakes += 1 }
        }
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

    /// Asks the rule once more before writing, whatever the button showed.
    private func save() -> Bool {
        guard fits else { return false }
        let entry = VehicleRecord(vehicle: vehicle, kind: .odometer, date: date)
        entry.odometer = value
        context.insert(entry)
        do {
            try context.saveOrRollback()
            return true
        } catch {
            failure = PersistenceFailure(error)
            return false
        }
    }
}
