//
//  VehicleSwitcher.swift
//  motlo
//
//  The vehicles in a menu, the current one checked, each with its plate under it.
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

/// The car button at the top left of the tabs other than the Garage, when
/// there is more than one car.
struct VehicleMenu: View {
    let vehicles: [Vehicle]
    let current: Vehicle
    @Binding var selectedVehicleID: String

    var body: some View {
        Menu {
            VehicleSwitcher(vehicles: vehicles, current: current, selectedVehicleID: $selectedVehicleID)
        } label: {
            Label(current.displayName, systemImage: "car")
        }
    }
}
