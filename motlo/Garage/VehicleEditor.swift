//
//  VehicleEditor.swift
//  motlo
//
//  Adding and editing a vehicle. Only the plate and the make are required; a
//  new vehicle also asks for today's mileage, which is what every later
//  estimate is built on.
//

import MotloData
import MotloDomain
import SwiftData
import SwiftUI

struct VehicleEditor: View {
    /// nil when adding.
    let vehicle: Vehicle?
    var onCreate: (Vehicle) -> Void = { _ in }

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var plate = ""
    @State private var make = ""
    @State private var model = ""
    @State private var modelYear: Int?
    @State private var fuel: FuelType?
    @State private var nickname = ""
    @State private var mileage: Int?
    @State private var confirmingDelete = false
    @FocusState private var focus: Field?

    private enum Field { case plate, make, model, year, nickname, mileage }

    var body: some View {
        NavigationStack {
            Form {
                Section("Plate") {
                    TextField("Plate", text: $plate, prompt: Text(verbatim: "34 ABC 123"))
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .focused($focus, equals: .plate)
                }

                Section("Vehicle") {
                    TextField("Make", text: $make, prompt: Text(verbatim: "Fiat"))
                        .autocorrectionDisabled()
                        .focused($focus, equals: .make)
                    TextField("Model", text: $model, prompt: Text(verbatim: "Egea"))
                        .autocorrectionDisabled()
                        .focused($focus, equals: .model)
                    FieldRow(title: "Year") {
                        TextField("Optional", value: $modelYear, format: .number.grouping(.never))
                            .keyboardType(.numberPad)
                            .focused($focus, equals: .year)
                    }
                    Picker("Fuel", selection: $fuel) {
                        Text("Not set").tag(FuelType?.none)
                        ForEach(FuelType.allCases, id: \.self) { Text($0.title).tag(Optional($0)) }
                    }
                }

                Section {
                    TextField("Name", text: $nickname, prompt: Text("Optional, e.g. White Egea"))
                        .focused($focus, equals: .nickname)
                } footer: {
                    Text("Shown instead of the make and model.")
                }

                if vehicle == nil {
                    Section {
                        FieldRow(title: "Mileage", suffix: DistanceUnit.kilometers.symbol) {
                            TextField("Required", value: $mileage, format: .number)
                                .keyboardType(.numberPad)
                                .focused($focus, equals: .mileage)
                        }
                    } footer: {
                        Text("Today's reading on the odometer.")
                    }
                }

                if vehicle != nil {
                    Section {
                        Button("Delete Vehicle", role: .destructive) { confirmingDelete = true }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(vehicle == nil ? "New Vehicle" : "Vehicle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(!canSave)
                }
                // The number pad has no return key.
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focus = nil }
                }
            }
            .confirmationDialog("Delete this vehicle?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                Button("Delete Vehicle", role: .destructive, action: delete)
            } message: {
                Text("Its records, reminders and documents are deleted with it.")
            }
            .onAppear(perform: load)
        }
    }

    private var canSave: Bool {
        !plate.trimmed.isEmpty && !make.trimmed.isEmpty && (vehicle != nil || (mileage ?? 0) > 0)
    }

    private func load() {
        guard let vehicle else { return focus = .plate }
        plate = vehicle.plate
        make = vehicle.make
        model = vehicle.model ?? ""
        modelYear = vehicle.modelYear
        fuel = vehicle.fuel
        nickname = vehicle.nickname ?? ""
    }

    private func save() {
        let target = vehicle ?? Vehicle()
        if vehicle == nil { context.insert(target) }
        // Plates are Latin capitals; a Turkish keyboard can still produce İ.
        target.plate = plate.trimmed.uppercased()
            .replacingOccurrences(of: "İ", with: "I")
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
        target.make = make.trimmed
        target.model = model.trimmed.nilIfEmpty
        target.modelYear = modelYear
        target.fuel = fuel
        target.nickname = nickname.trimmed.nilIfEmpty
        if vehicle == nil, let mileage {
            context.insert(OdometerReading(value: mileage, date: .now, vehicle: target))
            onCreate(target)
        }
        dismiss()
    }

    private func delete() {
        guard let vehicle else { return }
        context.delete(vehicle)
        dismiss()
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
