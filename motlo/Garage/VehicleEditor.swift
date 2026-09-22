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

    private enum Field { case plate, nickname, mileage }

    /// Open, the year turns into a wheel in place — the way a DatePicker does
    /// it, rather than pushing a screen for one number.
    @State private var pickingYear = false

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
                    TextField("Plate", text: plateField, prompt: Text("ABC 1234"))
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        // Latin letters whatever language the keyboard is in: a
                        // Turkish layout otherwise hands back İ for I.
                        .keyboardType(.asciiCapable)
                        .textContentType(.none)
                        .focused($focus, equals: .plate)
                }

                Section("Vehicle") {
                    NavigationLink {
                        CataloguePicker(title: "Make", searchPrompt: "Search makes",
                                        options: VehicleCatalogue.makes, selection: chosenMake)
                    } label: {
                        chosen("Make", value: make)
                    }

                    NavigationLink {
                        CataloguePicker(title: "Model", searchPrompt: "Search models",
                                        options: VehicleCatalogue.models(for: make), selection: $model)
                    } label: {
                        chosen("Model", value: model)
                    }
                    // Models belong to a make, so there is nothing to choose from yet.
                    .disabled(make.trimmed.isEmpty)

                    yearRow

                    Picker("Fuel", selection: $fuel) {
                        Text("Not set").tag(FuelType?.none)
                        ForEach(FuelType.allCases, id: \.self) { Text($0.title).tag(Optional($0)) }
                    }
                    .pickerStyle(.menu)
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

    /// Upper case as it is typed rather than on the way out, so what is on screen
    /// is what gets stored — including the İ a Turkish keyboard can still paste in.
    private var plateField: Binding<String> {
        Binding(get: { plate }, set: { typed in
            plate = typed.replacingOccurrences(of: "İ", with: "I").uppercased()
        })
    }

    /// A Golf is not a Ford, so picking a different make drops the model with it.
    /// The clearing lives here rather than in an `onChange`, which would also
    /// fire when `load()` fills the form in and would wipe a saved model.
    private var chosenMake: Binding<String> {
        Binding(get: { make }, set: { picked in
            if picked != make { model = "" }
            make = picked
        })
    }

    /// A row that reads as a choice: the value, or a grey prompt to make one.
    private func chosen(_ title: LocalizedStringKey, value: String) -> some View {
        LabeledContent(title) {
            Text(value.isEmpty ? String(localized: "Choose") : value)
                .foregroundStyle(value.isEmpty ? .secondary : .primary)
        }
    }

    private var yearStyle: AnyShapeStyle {
        if pickingYear { return AnyShapeStyle(.tint) }
        return modelYear == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary)
    }

    private var yearBackground: Color {
        pickingYear ? Color.accentColor.opacity(0.14) : Color(.tertiarySystemFill)
    }

    @ViewBuilder
    private var yearRow: some View {
        Button {
            focus = nil
            withAnimation(.snappy(duration: 0.25)) { pickingYear.toggle() }
        } label: {
            LabeledContent("Year") {
                // The same capsule a compact DatePicker puts its value in, so the
                // row reads as something to tap rather than a line of text.
                Text(modelYear.map(String.init) ?? String(localized: "Not set"))
                    .foregroundStyle(yearStyle)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(yearBackground, in: .rect(cornerRadius: 7, style: .continuous))
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)

        if pickingYear {
            Picker("Year", selection: $modelYear) {
                Text("Not set").tag(Int?.none)
                ForEach(Self.years, id: \.self) { year in
                    Text(verbatim: String(year)).tag(Int?.some(year))
                }
            }
            .pickerStyle(.wheel)
            .frame(maxHeight: 160)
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
        // Already upper case and Latin by the time it gets here; this is only
        // about the spacing someone typed.
        target.plate = plate.split(whereSeparator: \.isWhitespace).joined(separator: " ")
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
