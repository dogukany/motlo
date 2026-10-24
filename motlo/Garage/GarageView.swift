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
    /// Something paid: the amount is required.
    case expense(Vehicle)
    /// A service done: what it cost is optional.
    case maintenance(Vehicle)
    case odometer(Vehicle)
    case reminder(Vehicle, ReminderKind)
    /// Writing down that a reminder was done, which moves it on.
    case completing(Reminder)
    /// The next period of a policy or an inspection, and the record of it.
    case renewing(Document)
    case trip(Vehicle)
    case endingTrip(Trip)
    case document(Vehicle, DocumentKind)

    var id: String {
        switch self {
        case let .vehicle(vehicle): "vehicle-\(vehicle?.id.uuidString ?? "new")"
        case let .expense(vehicle): "expense-\(vehicle.id)"
        case let .maintenance(vehicle): "maintenance-\(vehicle.id)"
        case let .odometer(vehicle): "odometer-\(vehicle.id)"
        case let .reminder(vehicle, kind): "reminder-\(vehicle.id)-\(kind.rawValue)"
        case let .completing(reminder): "completing-\(reminder.id)"
        case let .renewing(document): "renewing-\(document.id)"
        case let .trip(vehicle): "trip-\(vehicle.id)"
        case let .endingTrip(trip): "ending-\(trip.id)"
        case let .document(vehicle, kind): "document-\(vehicle.id)-\(kind.rawValue)"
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
            .pushDestinations()
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: selectedVehicleID)
        }
        .sheet(item: $sheet) { sheet in
            GarageSheetView(sheet: sheet) { selectedVehicleID = $0.id.uuidString }
        }
    }
}

/// What each sheet shows; the Garage and the add button open the same ones.
struct GarageSheetView: View {
    let sheet: GarageSheet
    /// A vehicle just added or edited, to bring forward.
    let onVehicleSave: (Vehicle) -> Void

    var body: some View {
        switch sheet {
        case let .vehicle(vehicle):
            VehicleEditor(vehicle: vehicle, onSave: onVehicleSave)
        case let .expense(vehicle):
            RecordEditor(vehicle: vehicle, requiresAmount: true)
        case let .maintenance(vehicle):
            RecordEditor(vehicle: vehicle, kind: .maintenance)
        case let .odometer(vehicle):
            OdometerEditor(vehicle: vehicle)
        case let .reminder(vehicle, kind):
            ReminderEditor(vehicle: vehicle, kind: kind)
        case let .completing(reminder):
            if let vehicle = reminder.vehicle { RecordEditor(vehicle: vehicle, completing: reminder) }
        case let .renewing(document):
            if let vehicle = document.vehicle { DocumentEditor(vehicle: vehicle, document: document, mode: .renew) }
        case let .trip(vehicle):
            TripEditor(vehicle: vehicle)
        case let .endingTrip(trip):
            if let vehicle = trip.vehicle { TripEditor(vehicle: vehicle, trip: trip, ending: true) }
        case let .document(vehicle, kind):
            DocumentEditor(vehicle: vehicle, kind: kind)
        }
    }
}
