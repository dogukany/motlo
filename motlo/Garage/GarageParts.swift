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
    @ViewBuilder let label: MenuLabel

    @AppStorage("selectedVehicleID") private var selectedVehicleID = ""
    @State private var sheet: GarageSheet?

    /// In the owner's words: what was paid, the reading, a trip (or ending the
    /// one under way), and what to be
    /// reminded of, by what it is. A tax such as a road tax is a reminder of the
    /// tax kind; paying it is an expense.
    var body: some View {
        Menu {
            Button("Expense", systemImage: "creditcard") { sheet = .expense(vehicle) }
            Button("Odometer", systemImage: "gauge.with.dots.needle.33percent") { sheet = .odometer(vehicle) }
            if let trip = vehicle.tripUnderWay {
                Button("End Trip", systemImage: "flag.checkered") { sheet = .endingTrip(trip) }
            } else {
                Button("Trip", systemImage: "location") { sheet = .trip(vehicle) }
            }
            Button("Document", systemImage: "doc") {
                sheet = .document(vehicle, vehicle.hasRegistration ? .other : .registration)
            }
            Section("Remind Me") {
                Button("Insurance Policy", systemImage: "shield") { sheet = .document(vehicle, .insurance) }
                ForEach(ReminderKind.allCases, id: \.self) { kind in
                    Button { sheet = .reminder(vehicle, kind) } label: {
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
}
