//
//  GarageView.swift
//  motlo
//
//  Home: the selected vehicle on motlo's blue and what was paid for it.
//  Without a vehicle, the way to add one.
//

import SwiftData
import SwiftUI

/// Every sheet the Garage opens.
enum GarageSheet: Identifiable {
    case vehicle(Vehicle?)
    case expense(Vehicle)
    case odometer(Vehicle)
    case obligation(Vehicle)

    var id: String {
        switch self {
        case let .vehicle(vehicle): "vehicle-\(vehicle?.id.uuidString ?? "new")"
        case let .expense(vehicle): "expense-\(vehicle.id)"
        case let .odometer(vehicle): "odometer-\(vehicle.id)"
        case let .obligation(vehicle): "obligation-\(vehicle.id)"
        }
    }
}

struct GarageView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage("selectedVehicleID") private var selectedVehicleID = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sheet: GarageSheet?

    var body: some View {
        NavigationStack {
            Group {
                if let vehicle = vehicles.selected(selectedVehicleID) {
                    VehicleHome(vehicle: vehicle, vehicles: vehicles,
                                selectedVehicleID: $selectedVehicleID, sheet: $sheet)
                        .id(vehicle.id)
                        .transition(.opacity)
                } else {
                    EmptyGarage { sheet = .vehicle(nil) }
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: selectedVehicleID)
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case let .vehicle(vehicle):
                VehicleEditor(vehicle: vehicle) { selectedVehicleID = $0.id.uuidString }
            case let .expense(vehicle):
                ExpenseEditor(vehicle: vehicle, expense: nil)
            case let .odometer(vehicle):
                OdometerEditor(vehicle: vehicle)
            case let .obligation(vehicle):
                ObligationEditor(vehicle: vehicle)
            }
        }
    }
}
