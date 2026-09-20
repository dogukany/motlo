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
    @Distance private var unit
    @State private var confirmingDelete = false
    @FocusState private var focus: Field?

    private enum Field { case plate, model, nickname, mileage }

    /// Model years, newest first; a year or two ahead is normal for a new car.
    private static let years: [Int] = {
        let current = Calendar.current.component(.year, from: .now)
        return Array((1970...(current + 1)).reversed())
    }()

    var body: some View {
        NavigationStack {
            Form {
                Section("Plate") {
                    // The example is translated, not the field: plates are stored
                    // as typed and motlo does not know a country's format.
                    TextField("Plate", text: $plate, prompt: Text("ABC 1234"))
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .focused($focus, equals: .plate)
                }

                Section("Vehicle") {
                    NavigationLink {
                        MakePicker(selection: $make)
                    } label: {
                        LabeledContent("Make") {
                            Text(make.isEmpty ? String(localized: "Choose") : make)
                                .foregroundStyle(make.isEmpty ? .secondary : .primary)
                        }
                    }
                    FieldRow(title: "Model") {
                        TextField("Optional", text: $model)
                            .autocorrectionDisabled()
                            .focused($focus, equals: .model)
                    }
                    Picker("Year", selection: $modelYear) {
                        Text("Not set").tag(Int?.none)
                        ForEach(Self.years, id: \.self) { year in
                            Text(verbatim: String(year)).tag(Int?.some(year))
                        }
                    }
                    .pickerStyle(.navigationLink)
                    Picker("Fuel", selection: $fuel) {
                        Text("Not set").tag(FuelType?.none)
                        ForEach(FuelType.allCases, id: \.self) { Text($0.title).tag(Optional($0)) }
                    }
                    .pickerStyle(.navigationLink)
                }

                Section {
                    TextField("Name", text: $nickname, prompt: Text("Optional, e.g. White Egea"))
                        .focused($focus, equals: .nickname)
                } footer: {
                    Text("Shown instead of the make and model.")
                }

                if vehicle == nil {
                    Section {
                        FieldRow(title: "Mileage", suffix: unit.symbol) {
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
        // No auto-focus: raising the keyboard while the sheet is still sliding
        // up makes the whole form jump.
        guard let vehicle else { return }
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
            context.insert(OdometerReading(value: unit.kilometers(from: mileage), date: .now, vehicle: target))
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
