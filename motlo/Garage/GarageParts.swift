//
//  GarageParts.swift
//  motlo
//
//  The add menu: what there is to write down for a car, under any label. The
//  Garage puts it in its header's corner, Records in its navigation bar, the
//  way iOS sets "new" at the top right.
//

import SwiftUI

struct AddMenu<MenuLabel: View>: View {
    let vehicle: Vehicle
    /// Where what is picked is shown. Unset, the menu shows it itself; the
    /// Garage passes its own, since a sheet shown from inside its dark blue
    /// bar would take on the bar's dark appearance.
    var presenter: Binding<GarageSheet?>?
    @ViewBuilder let label: MenuLabel

    @AppStorage("selectedVehicleID") private var selectedVehicleID = ""
    @State private var sheet: GarageSheet?

    /// In the owner's words, by what they want to do: write down what happened
    /// (something paid, a service done, the reading, a trip or the end of the
    /// one under way), keep a document (a policy, an inspection, any other
    /// paper), or be reminded of something to do. A tax such as a road tax is a
    /// reminder of the tax kind; paying it is an expense. An inspection is a
    /// document: its validity end is what comes up, so it is no reminder.
    var body: some View {
        Menu {
            Button("Expense", systemImage: "creditcard") { open(.expense(vehicle)) }
            Button("Maintenance Done", systemImage: "wrench.and.screwdriver") { open(.maintenance(vehicle)) }
            Button("Odometer", systemImage: "gauge.with.dots.needle.33percent") { open(.odometer(vehicle)) }
            if let trip = vehicle.tripUnderWay {
                Button("End Trip", systemImage: "flag.checkered") { open(.endingTrip(trip)) }
            } else {
                Button("Trip", systemImage: "location") { open(.trip(vehicle)) }
            }
            Section("Documents") {
                Button("Insurance Policy", systemImage: "shield") { open(.document(vehicle, .insurance)) }
                Button("Inspection", systemImage: "checkmark.seal") { open(.document(vehicle, .inspection)) }
                Button("Document", systemImage: "doc") {
                    open(.document(vehicle, vehicle.hasRegistration ? .other : .registration))
                }
            }
            Section("Remind Me") {
                ForEach(ReminderKind.allCases, id: \.self) { kind in
                    Button { open(.reminder(vehicle, kind)) } label: {
                        Label { Text(kind.title) } icon: { Image(systemName: kind.systemImage) }
                    }
                }
            }
        } label: {
            label
        }
        .accessibilityLabel(Text("Add"))
        .sheet(item: $sheet) { sheet in
            GarageSheetView(sheet: sheet) { selectedVehicleID = $0.id.uuidString }
        }
    }

    private func open(_ picked: GarageSheet) {
        if let presenter {
            presenter.wrappedValue = picked
        } else {
            sheet = picked
        }
    }
}

extension AddMenu {
    init(vehicle: Vehicle, @ViewBuilder label: () -> MenuLabel) {
        self.init(vehicle: vehicle, presenter: nil, label: label)
    }
}
