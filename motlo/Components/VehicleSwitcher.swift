//
//  VehicleSwitcher.swift
//  motlo
//
//  Switching vehicles, wherever the switch is offered: the Garage's header
//  menu and the title menu on the other tabs.
//

import MotloData
import MotloDomain
import SwiftUI

/// The vehicles, the current one checked, each with what is next on it.
struct VehicleSwitcher: View {
    let vehicles: [Vehicle]
    let current: Vehicle
    @Binding var selectedVehicleID: String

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
        guard let next = vehicle.dueItems().first,
              let obligation = vehicle.obligations?.first(where: { $0.id == next.obligationID })
        else { return vehicle.plate }
        return "\(vehicle.plate) · \(obligation.name) · \(next.remaining.text)"
    }
}
