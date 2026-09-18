//
//  VehicleForm.swift
//  motlo
//
//  Adding and editing a vehicle. Only plate, make and mileage are required.
//

import MotloData
import MotloDomain
import SwiftData
import SwiftUI

struct VehicleForm: View {
    /// nil when adding a new vehicle.
    let vehicle: Vehicle?
    var onCreate: (Vehicle) -> Void = { _ in }

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var plate = ""
    @State private var countryCode = Locale.current.region?.identifier ?? "TR"
    @State private var make = ""
    @State private var model = ""
    @State private var modelYear: Int?
    @State private var fuel: FuelType?
    @State private var odometer: Int?
    @State private var nickname = ""
    @State private var confirmingDelete = false
    @FocusState private var focus: Field?

    private enum Field { case plate, make, model, year, mileage, nickname }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Plate", text: $plate)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .focused($focus, equals: .plate)
                    if vehicle == nil {
                        Picker("Country", selection: $countryCode) {
                            ForEach(Self.countries, id: \.code) { Text($0.name).tag($0.code) }
                        }
                        .pickerStyle(.navigationLink)
                    }
                }

                Section {
                    TextField("Make", text: $make)
                        .focused($focus, equals: .make)
                    TextField("Model", text: $model)
                        .focused($focus, equals: .model)
                    TextField("Year", value: $modelYear, format: .number.grouping(.never))
                        .keyboardType(.numberPad)
                        .focused($focus, equals: .year)
                    Picker("Fuel", selection: $fuel) {
                        Text("Not set").tag(FuelType?.none)
                        ForEach(FuelType.allCases, id: \.self) { Text($0.title).tag(Optional($0)) }
                    }
                }

                if vehicle == nil {
                    Section {
                        HStack {
                            TextField("Current mileage", value: $odometer, format: .number)
                                .keyboardType(.numberPad)
                                .focused($focus, equals: .mileage)
                            Text(Country(code: countryCode).distanceUnit.symbol)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section {
                    TextField("Nickname", text: $nickname, prompt: Text("Nickname, e.g. White Egea"))
                        .focused($focus, equals: .nickname)
                }

                if vehicle != nil {
                    Section {
                        Button("Delete Vehicle", role: .destructive) { confirmingDelete = true }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(vehicle == nil ? "New Vehicle" : "Edit Vehicle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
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
                Text("All of its records and documents are deleted too.")
            }
            .onAppear(perform: load)
        }
    }

    private var canSave: Bool {
        !plate.trimmed.isEmpty && !make.trimmed.isEmpty && (vehicle != nil || (odometer ?? 0) > 0)
    }

    private func load() {
        guard let vehicle else { return }
        plate = vehicle.plate
        make = vehicle.make
        model = vehicle.model ?? ""
        modelYear = vehicle.modelYear
        fuel = vehicle.fuel
        nickname = vehicle.nickname ?? ""
    }

    private func save() {
        let target: Vehicle
        if let vehicle {
            target = vehicle
        } else {
            target = Vehicle(plate: "", make: "", countryCode: countryCode)
            context.insert(target)
        }
        // Plates are Latin capitals; a Turkish keyboard can still type İ.
        target.plate = plate.trimmed.uppercased()
            .replacingOccurrences(of: "İ", with: "I")
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
        target.make = make.trimmed
        target.model = model.trimmed.nilIfEmpty
        target.modelYear = modelYear
        target.fuel = fuel
        target.nickname = nickname.trimmed.nilIfEmpty
        if vehicle == nil, let odometer {
            _ = OdometerReading(value: odometer, date: .now, vehicle: target)
            onCreate(target)
        }
        dismiss()
    }

    private func delete() {
        guard let vehicle else { return }
        context.delete(vehicle)
        dismiss()
    }

    private static let countries: [(code: String, name: String)] = Locale.Region.isoRegions
        .map(\.identifier)
        .filter { $0.count == 2 && $0.allSatisfy(\.isLetter) }
        .compactMap { code in Locale.current.localizedString(forRegionCode: code).map { (code, $0) } }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
