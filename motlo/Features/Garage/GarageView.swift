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
                    EmptyState(title: "Your garage is empty", systemImage: "car",
                               detail: "Add your car to keep track of what it costs.") {
                        Button("Add Vehicle") { router.sheet = .vehicle(nil) }.emptyStateAction()
                    }
                }
            }
            .pushDestinations()
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: selectedVehicleID)
        }
    }
}
