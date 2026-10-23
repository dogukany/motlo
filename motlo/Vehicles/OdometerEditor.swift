//
//  OdometerEditor.swift
//  motlo
//
//  Writing the odometer down without an expense: the reading large at the top,
//  and under it the last one, or how far the car has come since. Then the day
//  it was read. A reading only moves the car forward; one below the current
//  reading is a typo, put right in the vehicle form.
//

import SwiftData
import SwiftUI

struct OdometerEditor: View {
    let vehicle: Vehicle

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool
    @State private var reading = ""
    @State private var date = Date.now
    @State private var saveFailed = false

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
                        Text(verbatim: Distance.symbol)
                            .font(.title.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                } footer: {
                    if let hint {
                        Text(verbatim: hint).foregroundStyle(isBehind ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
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
                    Button("Save", action: save).disabled(value <= 0 || isShort)
                }
            }
            .alert("Couldn't save", isPresented: $saveFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Please try again.")
            }
            .onAppear { focused = true }
        }
    }

    private var value: Int { NumberText.int(reading) ?? 0 }

    /// Not past the reading the car already has.
    private var isShort: Bool {
        guard let current = vehicle.odometer else { return false }
        return value <= current
    }

    /// Short of the current reading with as many digits typed as it has: a typo,
    /// not a number still being typed.
    private var isBehind: Bool {
        guard isShort, let current = vehicle.odometer else { return false }
        return String(value).count >= String(current).count
    }

    /// The current reading while typing towards it, then how far past it.
    private var hint: String? {
        guard let current = vehicle.odometer else { return nil }
        if isBehind { return String(localized: "Not past the last reading, \(Distance.format(current))") }
        if reading.isEmpty || isShort { return String(localized: "Last reading \(Distance.format(current))") }
        return "+\(Distance.format(value - current))"
    }

    private func save() {
        context.insert(OdometerReading(value: value, date: date, vehicle: vehicle))
        do {
            try context.save()
            dismiss()
        } catch {
            context.rollback()
            saveFailed = true
        }
    }
}
