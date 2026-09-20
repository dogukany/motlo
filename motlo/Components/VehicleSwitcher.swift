//
//  VehicleSwitcher.swift
//  motlo
//
//  Switching vehicles, wherever the switch is offered: the Garage's header
//  menu and the title menu on the other tabs.
//

import MotloData
import SwiftUI

/// The vehicles, the current one checked, each with what is next on it.
struct VehicleSwitcher: View {
    let vehicles: [Vehicle]
    let current: Vehicle
    @Binding var selectedVehicleID: String
    @Distance private var unit

    var body: some View {
        // Buttons rather than a Picker: a menu shows a Button's second Text as a subtitle.
        ForEach(vehicles) { vehicle in
            Button { selectedVehicleID = vehicle.id.uuidString } label: {
                if vehicle.id == current.id {
                    Label(vehicle.displayName, systemImage: "checkmark")
                } else {
                    Text(vehicle.displayName)
                }
                Text(summary(of: vehicle))
            }
        }
    }

    private func summary(of vehicle: Vehicle) -> String {
        guard let next = vehicle.upcoming().first?.due else { return vehicle.plate }
        return "\(vehicle.plate) · \(next.title) · \(next.value(unit: unit))"
    }
}
