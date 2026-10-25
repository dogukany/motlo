//
//  GarageView.swift
//  motlo
//
//  Home: the selected vehicle on motlo's blue and what was paid for it.
//  Without a vehicle, the way to add one.
//

import SwiftData
import SwiftUI

struct GarageView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage(PreferenceKey.selectedVehicleID) private var selectedVehicleID = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppRouter.self) private var router

    var body: some View {
        NavigationStack {
            Group {
                if let vehicle = vehicles.selected(selectedVehicleID) {
                    VehicleHome(vehicle: vehicle, vehicles: vehicles, selectedVehicleID: $selectedVehicleID)
                        .id(vehicle.id)
                        .transition(.opacity)
                } else {
                    EmptyGarage { router.sheet = .vehicle(nil) }
                }
            }
            .pushDestinations()
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: selectedVehicleID)
        }
    }
}
