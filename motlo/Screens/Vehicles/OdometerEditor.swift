import MotloKit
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
    @State private var failure: PersistenceFailure?

    /// 9,999,999: more than any car is driven, and still fits the width.
    static let maxDigits = 7

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    VStack(spacing: 12) {
                        ReadingNumber(vehicle: vehicle, reading: value)
                            .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: reading)
                        ReadingLine(vehicle: vehicle, reading: value, date: date, isWrong: isWrong, onCard: true)
                    }
                    .entryCard(isActive: !choosesDay)
                    .tapsWhenWrong(isWrong)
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
    }

    private func type(_ digit: Character) {
        reading = NumberText.appendingDigit(digit, to: reading, maxDigits: Self.maxDigits)
    }

    private func delete() {
        if !reading.isEmpty { reading.removeLast() }
    }

    private var value: Int? { NumberText.positiveInt(reading) }

    /// The same rule as every other reading: none on an earlier day higher,
    /// none on a later day lower. A day in the past can take a lower one.
    private var fits: Bool {
        value.map { vehicle.readingFits($0, on: date) } ?? false
    }

    private var isWrong: Bool {
        vehicle.readingIsWrong(value, on: date, isTyping: true)
    }

    /// Asks the rule once more before writing, whatever the button showed.
    private func save() -> Bool {
        guard fits, let value else { return false }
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
