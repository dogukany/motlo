//
//  EditorSheetView.swift
//  motlo
//
//  The form each of `AppRouter.Sheet` shows. `RootView` shows it over the
//  tabs; screens set `router.sheet`.
//

import SwiftUI

/// What each sheet shows. One that belongs to a vehicle shows nothing once the
/// vehicle is gone.
struct EditorSheetView: View {
    let sheet: AppRouter.Sheet
    /// A vehicle just added or edited, to bring forward.
    let onVehicleSave: (Vehicle) -> Void

    @Environment(\.currency) private var currency

    var body: some View {
        switch sheet {
        case let .vehicle(vehicle):
            VehicleEditor(vehicle: vehicle, onSave: onVehicleSave)
        case let .odometer(vehicle):
            OdometerEditor(vehicle: vehicle)
        case let .expense(vehicle):
            RecordEditor(vehicle: vehicle, currency: currency)
        case let .tripExpense(trip):
            if let vehicle = trip.vehicle { RecordEditor(vehicle: vehicle, trip: trip, currency: currency) }
        case let .editingRecord(record):
            if let vehicle = record.vehicle { RecordEditor(vehicle: vehicle, record: record, currency: currency) }
        case let .reminder(vehicle, kind):
            ReminderEditor(vehicle: vehicle, kind: kind)
        case let .editingReminder(reminder):
            if let vehicle = reminder.vehicle { ReminderEditor(vehicle: vehicle, reminder: reminder) }
        case let .completing(reminder):
            if let vehicle = reminder.vehicle { RecordEditor(vehicle: vehicle, completing: reminder, currency: currency) }
        case let .document(vehicle, kind, coverage):
            DocumentEditor(vehicle: vehicle, kind: kind, coverage: coverage)
        case let .editingDocument(document):
            if let vehicle = document.vehicle { DocumentEditor(vehicle: vehicle, document: document, mode: .edit) }
        case let .renewing(document):
            if let vehicle = document.vehicle { DocumentEditor(vehicle: vehicle, document: document, mode: .renew) }
        case let .trip(vehicle):
            TripEditor(vehicle: vehicle)
        case let .editingTrip(trip):
            if let vehicle = trip.vehicle { TripEditor(vehicle: vehicle, trip: trip) }
        case let .endingTrip(trip):
            if let vehicle = trip.vehicle { TripEditor(vehicle: vehicle, trip: trip, ending: true) }
        }
    }
}
