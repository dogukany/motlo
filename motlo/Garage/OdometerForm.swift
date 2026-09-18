//
//  OdometerForm.swift
//  motlo
//
//  Entering the current mileage. It feeds the daily average behind every
//  distance-based reminder.
//

import MotloData
import MotloDomain
import SwiftUI

struct OdometerForm: View {
    let vehicle: Vehicle

    @Environment(\.dismiss) private var dismiss
    @State private var value: Int?
    @State private var date = Date.now

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        TextField("Mileage", value: $value, format: .number,
                                  prompt: Text(vehicle.lastOdometer.map { $0.value.formatted() } ?? ""))
                            .keyboardType(.numberPad)
                            .font(.title2.weight(.semibold))
                            .fontDesign(.rounded)
                        Text(vehicle.distanceUnit.symbol)
                            .foregroundStyle(.secondary)
                    }
                    DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
                } footer: {
                    if let last = vehicle.lastOdometer, let value, value < last.value {
                        Text("Lower than the last entry, \(vehicle.distanceUnit.format(last.value)).")
                            .foregroundStyle(.statusSoon)
                    }
                }
            }
            .navigationTitle("Mileage")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(value == nil)
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func save() {
        guard let value else { return }
        _ = OdometerReading(value: value, date: date, vehicle: vehicle)
        dismiss()
    }
}
