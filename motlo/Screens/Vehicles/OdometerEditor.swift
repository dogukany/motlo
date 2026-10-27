import SwiftData
import SwiftUI

struct OdometerEditor: View {
    let vehicle: Vehicle

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool
    @State private var reading = ""
    @State private var date = Date.now
    @State private var failure: PersistenceFailure?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        NumberField(title: "Odometer", text: $reading,
                                    prompt: Text(verbatim: (vehicle.odometer ?? 0).formatted(.number.grouping(.never))))
                            .font(.system(size: 44, weight: .semibold))
                            .monospacedDigit()
                            .focused($focused)
                        Text(verbatim: vehicle.distanceUnit.symbol)
                            .font(.title.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                } footer: {
                    if let hint {
                        Text(verbatim: hint).foregroundStyle(isWrong ? AnyShapeStyle(Color.overdue) : AnyShapeStyle(.secondary))
                    }
                }
                Section {
                    DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
                }
            }
            .navigationTitle("Odometer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(value <= 0 || !fits)
                }
            }
            .persistenceAlert($failure)
            .onAppear { focused = true }
        }
    }

    private var value: Int { NumberText.positiveInt(reading) ?? 0 }

    /// The same rule as every other reading: none on an earlier day higher,
    /// none on a later day lower. A day in the past can take a lower one.
    private var fits: Bool {
        value > 0 && vehicle.readingFits(value, on: date)
    }

    /// Said only once as many digits are typed as the last reading has, or
    /// more: before that it is a number still being typed, not a mistake.
    private var isWrong: Bool {
        guard value > 0, !fits, let current = vehicle.odometer else { return false }
        return String(value).count >= String(current).count
    }

    private var hint: String? {
        guard let current = vehicle.odometer else { return nil }
        let unit = vehicle.distanceUnit
        if isWrong { return String(localized: "This reading doesn't fit the readings before and after this day.") }
        if value <= current { return String(localized: "Last reading \(unit.format(current))") }
        return "+\(unit.format(value - current))"
    }

    private func save() {
        let entry = VehicleRecord(vehicle: vehicle, kind: .odometer, date: date)
        entry.odometer = value
        context.insert(entry)
        do {
            try context.saveOrRollback()
            dismiss()
        } catch {
            failure = PersistenceFailure(error)
        }
    }
}
