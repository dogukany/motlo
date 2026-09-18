//
//  VehicleSwitcher.swift
//  motlo
//
//  Every tab shows the selected vehicle; its name is the navigation title and
//  the title menu switches vehicles.
//

import MotloData
import MotloDomain
import SwiftUI

/// Menu items for the vehicles, the current one checked, each with what's next.
struct VehicleSwitcher: View {
    let vehicles: [Vehicle]
    let current: Vehicle
    @Binding var selectedVehicleID: String

    var body: some View {
        // Buttons rather than a Picker: menus show a Button's second Text as a subtitle.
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
        guard let next = vehicle.dueItems().first else { return vehicle.plate }
        return "\(vehicle.plate) · \(String(localized: next.subject.title)) · \(next.value(in: vehicle.distanceUnit))"
    }
}

extension Array where Element == Vehicle {
    /// The vehicle chosen in any tab, or the first one.
    func selected(_ id: String) -> Vehicle? {
        first { $0.id.uuidString == id } ?? first
    }
}
