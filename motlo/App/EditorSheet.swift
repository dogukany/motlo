//
//  EditorSheet.swift
//  motlo
//
//  The forms opened as sheets, by what they are for, and the form each one
//  shows. The Garage, the add menu, Trips and Settings open them the same way.
//

import SwiftUI

/// Every form a tab opens as a sheet: adding or editing a vehicle, writing
/// something down, a reminder, a document, a trip.
enum EditorSheet: Identifiable {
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

/// What each sheet shows; every tab and the add menu open the same ones.
struct EditorSheetView: View {
    let sheet: EditorSheet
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
