//
//  VehicleSwitcher.swift
//  motlo
//
//  The vehicles in a menu, the current one checked, each with its plate under
//  it: the Garage's car menu and the car button of the Records tab.
//

import SwiftUI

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
                if let plate = vehicle.plate { Text(verbatim: plate) }
            }
        }
    }
}
