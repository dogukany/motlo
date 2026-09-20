//
//  MileageEditor.swift
//  motlo
//
//  Entering today's mileage, and the list of what was entered before. A second
//  entry on a day the owner already logged replaces it rather than piling up.
//

import MotloData
import MotloDomain
import SwiftData
import SwiftUI

struct MileageEditor: View {
    let vehicle: Vehicle
    /// An existing entry being corrected.
    var reading: OdometerReading?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var value: Int?
    @State private var date = Date.now
    @FocusState private var focused: Bool

    @Distance private var unit

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    FieldRow(title: "Mileage", suffix: unit.symbol) {
                        TextField("Mileage", value: $value, format: .number,
                                  prompt: Text(vehicle.latestMileage.map { unit.value(kilometers: $0).formatted() } ?? ""))
                            .keyboardType(.numberPad)
                            .focused($focused)
                    }
                    DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
                } footer: {
                    if let warning {
                        Label(warning, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.statusSoon)
                    } else if let last = vehicle.odometerHistory.latest {
                        Text("Last entry \(unit.format(last.value)) on \(last.date.short).")
                    }
                }
            }
            .navigationTitle(reading == nil ? "Update Mileage" : "Mileage")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled((value ?? 0) <= 0)
                }
            }
            .onAppear(perform: load)
            .task {
                // After the sheet has settled: a keyboard rising into a sheet
                // that is still moving makes the form jump.
                try? await Task.sleep(for: .milliseconds(350))
                focused = true
            }
        }
        .presentationDetents([.medium])
    }

    /// A reading that goes backwards is usually a typo, but it can be a correction,
    /// so it is a warning and not a rule.
    private var warning: String? {
        guard let value, let last = vehicle.odometerHistory.latest, last.date <= date,
              unit.kilometers(from: value) < last.value
        else { return nil }
        return String(localized: "Lower than the last entry, \(unit.format(last.value)).")
    }

    private func load() {
        if let reading {
            value = unit.value(kilometers: reading.value)
            date = reading.date
        }
    }

    private func save() {
        guard let value else { return }
        let kilometers = unit.kilometers(from: value)
        if let reading {
            reading.value = kilometers
            reading.date = date
        } else if let sameDay = sameDayReading {
            // One entry a day: the newer number is the one that counts.
            sameDay.value = kilometers
        } else {
            context.insert(OdometerReading(value: kilometers, date: date, vehicle: vehicle))
        }
        dismiss()
    }

    /// A manual entry already made on the chosen day. Readings that came in with a
    /// record belong to that record and are left alone.
    private var sameDayReading: OdometerReading? {
        (vehicle.odometerReadings ?? []).first {
            $0.record == nil && Calendar.current.isDate($0.date, inSameDayAs: date)
        }
    }
}

/// Every mileage motlo knows about, newest first, and where each one came from.
struct MileageHistoryView: View {
    let vehicle: Vehicle

    @Environment(\.modelContext) private var context
    @State private var editing: OdometerReading?
    @State private var adding = false

    @Distance private var unit

    var body: some View {
        List {
            if let perDay = vehicle.odometerHistory.dailyDistance(now: .now) {
                Section {
                    LabeledContent("Average") {
                        Text("\(unit.format(Int(perDay.rounded()))) a day").figure()
                    }
                } footer: {
                    Text("From the entries of the last year.")
                }
            }
            Section("Entries") {
                if readings.isEmpty {
                    Text("No mileage entered yet.")
                        .foregroundStyle(.secondary)
                }
                ForEach(readings) { reading in
                    row(reading)
                }
            }
        }
        .navigationTitle("Mileage")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Update Mileage", systemImage: "plus") { adding = true }
            }
        }
        .sheet(isPresented: $adding) { MileageEditor(vehicle: vehicle) }
        .sheet(item: $editing) { MileageEditor(vehicle: vehicle, reading: $0) }
    }

    private var readings: [OdometerReading] {
        (vehicle.odometerReadings ?? []).sorted { ($0.date, $0.value) > ($1.date, $1.value) }
    }

    @ViewBuilder
    private func row(_ reading: OdometerReading) -> some View {
        let source = reading.record
        LabeledContent {
            Text(unit.format(reading.value)).figure()
        } label: {
            VStack(alignment: .leading, spacing: 1) {
                Text(reading.date.long)
                Text(source.map(\.title) ?? String(localized: "Entered by hand"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .contentShape(.rect)
        .onTapGesture { if source == nil { editing = reading } }
        .swipeActions {
            if source == nil {
                Button("Delete", systemImage: "trash", role: .destructive) { context.delete(reading) }
            }
        }
    }
}
