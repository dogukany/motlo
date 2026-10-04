//
//  GarageView.swift
//  motlo
//
//  Home: the selected vehicle on motlo's blue, what it cost this month and this
//  year, and what was last paid. Without a vehicle, the way to add one.
//

import MotloData
import MotloDomain
import SwiftData
import SwiftUI

/// Every sheet the Garage opens. The editors themselves are shared with the Expenses tab.
enum GarageSheet: Identifiable {
    case vehicle(Vehicle?)
    case expense(Vehicle)
    case editExpense(Expense)
    case settings
    case paywall

    var id: String {
        switch self {
        case let .vehicle(vehicle): "vehicle-\(vehicle?.id.uuidString ?? "new")"
        case let .expense(vehicle): "expense-\(vehicle.id)"
        case let .editExpense(expense): "edit-\(expense.id)"
        case .settings: "settings"
        case .paywall: "paywall"
        }
    }
}

struct GarageView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage("selectedVehicleID") private var selectedVehicleID = ""
    @Environment(PremiumStore.self) private var premium
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sheet: GarageSheet?

    var body: some View {
        NavigationStack {
            Group {
                if let vehicle = vehicles.selected(selectedVehicleID) {
                    VehicleHome(vehicle: vehicle, vehicles: vehicles,
                                isLocked: vehicles.isLocked(vehicle, isPro: premium.isPro),
                                selectedVehicleID: $selectedVehicleID, sheet: $sheet)
                        .id(vehicle.id)
                        .transition(.opacity)
                } else {
                    EmptyGarage { sheet = .vehicle(nil) } settings: { sheet = .settings }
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
            case let .editExpense(expense):
                if let vehicle = expense.vehicle { ExpenseEditor(vehicle: vehicle, expense: expense) }
            case .settings:
                SettingsView()
            case .paywall:
                PaywallView()
            }
        }
    }
}
