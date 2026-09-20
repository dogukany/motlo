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

    /// One number and a date it almost never needs. A form with a navigation bar
    /// and two labelled rows was a whole screen's worth of frame around a field
    /// you type four digits into, so this is just the field: the number at the
    /// size you are reading it, the last entry under it, and one button.
    var body: some View {
        VStack(spacing: 16) {
            Text(reading == nil ? "Update Mileage" : "Mileage")
                .font(.headline)

            HStack(alignment: .firstTextBaseline, spacing: 7) {
                TextField("Mileage", value: $value, format: .number,
                          prompt: Text(verbatim: placeholder))
                    .font(.system(size: 44, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .multilineTextAlignment(.trailing)
                    .keyboardType(.numberPad)
                    .focused($focused)
                    .fixedSize()
                Text(unit.symbol)
                    .font(.title3.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)

            // A fixed height, so the sheet does not jump when the warning appears.
            note.frame(height: 36)

            DatePicker("Date", selection: $date, in: ...Date.now, displayedComponents: .date)
                .labelsHidden()

            Button(action: save) {
                Text("Save").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled((value ?? 0) <= 0)
        }
        .padding(.horizontal, 24)
        .padding(.top, 22)
        .padding(.bottom, 18)
        .presentationDetents([.height(300)])
        .presentationDragIndicator(.visible)
        // Without a Form under it the sheet falls back to a translucent
        // background and the garage shows through the numbers.
        .presentationBackground(Color.surface)
        .onAppear(perform: load)
        .task {
            // After the sheet has settled: a keyboard rising into a sheet that is
            // still moving makes the whole thing jump.
            try? await Task.sleep(for: .milliseconds(350))
            focused = true
        }
    }

    /// The last mileage, greyed out behind the field: the number you are about
    /// to beat, and something to type over.
    private var placeholder: String {
        vehicle.latestMileage.map { unit.value(kilometers: $0).formatted() } ?? "0"
    }

    @ViewBuilder
    private var note: some View {
        if let warning {
            Label(warning, systemImage: "exclamationmark.triangle")
                .font(.footnote)
                .foregroundStyle(.statusSoon)
                .multilineTextAlignment(.center)
        } else if let last = vehicle.odometerHistory.latest {
            Text("Last entry \(unit.format(last.value)) on \(last.date.short).")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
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
