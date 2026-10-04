//
//  VehicleEditor.swift
//  motlo
//
//  Adds a vehicle or edits one. Only the make is required. The currency is
//  fixed once the vehicle has expenses, so totals never mix currencies.
//  Deleting asks first: the expenses go with it, on every synced device.
//

import MotloData
import MotloDomain
import SwiftData
import SwiftUI

struct VehicleEditor: View {
    let vehicle: Vehicle?
    var onSave: (Vehicle) -> Void = { _ in }

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var make = ""
    @State private var model = ""
    @State private var modelYear: Int?
    @State private var nickname = ""
    @State private var plate = ""
    @State private var odometer: Int?
    @State private var currencyCode = Vehicle.localCurrencyCode
    @State private var confirmingDeletion = false
    @State private var saveFailed = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    FieldRow(title: "Make") {
                        TextField("Make", text: $make, prompt: Text(verbatim: "Toyota"))
                    }
                    FieldRow(title: "Model") {
                        TextField("Model", text: $model, prompt: Text(verbatim: "Corolla"))
                    }
                    FieldRow(title: "Year") {
                        TextField("Year", value: $modelYear, format: .number.grouping(.never),
                                  prompt: Text(verbatim: "2020"))
                            .keyboardType(.numberPad)
                    }
                }
                Section {
                    FieldRow(title: "Plate") {
                        TextField("Plate", text: $plate, prompt: Text("Optional"))
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                    }
                    FieldRow(title: "Nickname") {
                        TextField("Nickname", text: $nickname, prompt: Text("Optional"))
                    }
                }
                Section {
                    FieldRow(title: "Odometer", suffix: Distance.symbol) {
                        TextField("Odometer", value: $odometer, format: .number.grouping(.never), prompt: Text(verbatim: "0"))
                            .keyboardType(.numberPad)
                    }
                    NavigationLink {
                        CurrencyPicker(code: $currencyCode)
                    } label: {
                        LabeledContent("Currency", value: Money.name(currencyCode))
                    }
                    .disabled(vehicle?.canChangeCurrency == false)
                } footer: {
                    if vehicle?.canChangeCurrency == false {
                        Text("The currency can't change once the vehicle has expenses.")
                    }
                }
                if vehicle != nil {
                    Section {
                        Button("Delete Vehicle", role: .destructive) { confirmingDeletion = true }
                    }
                }
            }
            .navigationTitle(vehicle == nil ? "New Vehicle" : "Edit Vehicle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(make.nonEmpty == nil)
                }
            }
            .confirmationDialog("Delete this vehicle?", isPresented: $confirmingDeletion, titleVisibility: .visible) {
                Button("Delete Vehicle and Expenses", role: .destructive, action: delete)
            } message: {
                Text("Its expenses are deleted too, on every device that syncs with it.")
            }
            .alert("Couldn't save", isPresented: $saveFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Please try again.")
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        guard let vehicle else { return }
        make = vehicle.make
        model = vehicle.model ?? ""
        modelYear = vehicle.modelYear
        nickname = vehicle.nickname ?? ""
        plate = vehicle.plate ?? ""
        odometer = vehicle.odometer
        currencyCode = vehicle.currencyCode
    }

    private func save() {
        let target = vehicle ?? Vehicle()
        if vehicle == nil { context.insert(target) }
        target.make = make.trimmed
        target.model = model.nonEmpty
        target.modelYear = modelYear
        target.nickname = nickname.nonEmpty
        target.plate = plate.nonEmpty?.uppercased()
        target.odometer = odometer.flatMap { $0 > 0 ? $0 : nil }
        if target.canChangeCurrency { target.currencyCode = currencyCode }
        do {
            try context.save()
            onSave(target)
            dismiss()
        } catch {
            context.rollback()
            saveFailed = true
        }
    }

    private func delete() {
        guard let vehicle else { return }
        context.delete(vehicle)
        try? context.save()
        dismiss()
    }
}
