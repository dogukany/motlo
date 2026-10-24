//
//  AddMenu.swift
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

    @Environment(AppRouter.self) private var router

    /// In the owner's words, by what they want to do: write down what happened
    /// (something paid, a service done, the reading, a trip or the end of the
    /// one under way), keep a document (a policy, an inspection, any other
    /// paper), or be reminded of something to do. A tax such as a road tax is a
    /// reminder of the tax kind; paying it is a record. An inspection is a
    /// document: its validity end is what comes up, so it is no reminder.
    var body: some View {
        Menu {
            Button("Expense", systemImage: "creditcard") { router.sheet = .expense(vehicle) }
            Button("Maintenance Done", systemImage: "wrench.and.screwdriver") { router.sheet = .maintenance(vehicle) }
            Button("Odometer", systemImage: "gauge.with.dots.needle.33percent") { router.sheet = .odometer(vehicle) }
            if let trip = vehicle.tripUnderWay {
                Button("End Trip", systemImage: "flag.checkered") { router.sheet = .endingTrip(trip) }
            } else {
                Button("Trip", systemImage: "location") { router.sheet = .trip(vehicle) }
            }
            Section("Documents") {
                Button("Insurance Policy", systemImage: "shield") { router.sheet = .document(vehicle, .insurance) }
                Button("Inspection", systemImage: "checkmark.seal") { router.sheet = .document(vehicle, .inspection) }
                Button("Document", systemImage: "doc") {
                    router.sheet = .document(vehicle, vehicle.hasRegistration ? .other : .registration)
                }
            }
            Section("Remind Me") {
                ForEach(ReminderKind.allCases, id: \.self) { kind in
                    Button { router.sheet = .reminder(vehicle, kind) } label: {
                        Label { Text(kind.title) } icon: { Image(systemName: kind.systemImage) }
                    }
                }
            }
        } label: {
            label
        }
        .accessibilityLabel(Text("Add"))
    }
}
