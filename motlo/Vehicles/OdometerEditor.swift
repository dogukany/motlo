//
//  OdometerEditor.swift
//  motlo
//
//  Writing the odometer down without an expense: the reading large in the
//  middle, the current one standing in for it until a digit is typed, and under
//  it how far the car has come since. motlo's keypad below and Save under the
//  thumb. A reading only moves the car forward; one below the current reading
//  is a typo, put right in the vehicle form.
//

import SwiftData
import SwiftUI

struct OdometerEditor: View {
    let vehicle: Vehicle

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var reading = KeypadEntry(fractionDigits: 0, maxWholeDigits: 7)
    @State private var saveFailed = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                display
                    .frame(maxHeight: .infinity)
                Keypad(entry: $reading)
                    .padding(.horizontal, 16)
                saveButton
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, 8)
            }
            .navigationTitle("Odometer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark", role: .cancel) { dismiss() }
                }
            }
            .alert("Couldn't save", isPresented: $saveFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Please try again.")
            }
        }
        .presentationBackground(Color.canvas)
    }

    // MARK: - The reading

    private var display: some View {
        VStack(spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(verbatim: reading.isEmpty ? (vehicle.odometer ?? 0).formatted() : reading.formatted())
                    .font(.system(size: 64, weight: .semibold))
                    .foregroundStyle(reading.isEmpty ? .tertiary : .primary)
                    .contentTransition(.numericText())
                Caret(height: 48)
                    .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 4 }
                Text(verbatim: Distance.symbol)
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .padding(.horizontal, 24)
            .animation(.snappy(duration: 0.2), value: reading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Odometer"))
            .accessibilityValue(Text(verbatim: Distance.format(reading.isEmpty ? vehicle.odometer ?? 0 : value)))

            Text(verbatim: hint ?? " ")
                .font(.footnote)
                .foregroundStyle(isBehind ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
                .lineLimit(1)
        }
    }

    private var value: Int { NSDecimalNumber(decimal: reading.value).intValue }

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

    // MARK: - Save

    private var saveButton: some View {
        Button(action: save) {
            Text("Save")
                .font(.headline)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.extraLarge)
        .tint(Color.brand)
        .disabled(reading.isEmpty || value <= 0 || isShort)
    }

    private func save() {
        context.insert(OdometerReading(value: value, vehicle: vehicle))
        do {
            try context.save()
            dismiss()
        } catch {
            context.rollback()
            saveFailed = true
        }
    }
}
