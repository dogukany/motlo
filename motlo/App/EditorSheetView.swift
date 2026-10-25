//
//  EditorSheetView.swift
//  motlo
//
//  The form each of `AppRouter.Sheet` shows. `RootView` shows it over the
//  tabs; screens set `router.sheet`. The free plan is enforced here, in one
//  place: a second vehicle, or any form for a vehicle beyond the free one
//  once Pro has ended, shows motlo Pro instead.
//

import SwiftData
import SwiftUI

/// What each sheet shows. One that belongs to a vehicle shows nothing once the
/// vehicle is gone.
struct EditorSheetView: View {
    let sheet: AppRouter.Sheet
    /// A vehicle just added or edited, to bring forward.
    let onVehicleSave: (Vehicle) -> Void

    @Environment(\.currency) private var currency
    @Environment(ProStore.self) private var pro
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]

    var body: some View {
        if needsPro {
            // Asked for, it closes once Pro is on; reached from a form, the
            // form takes its place.
            PaywallView(closesOnUnlock: isProSheet)
        } else {
            form
        }
    }

    private var isProSheet: Bool {
        if case .pro = sheet { true } else { false }
    }

    /// A vehicle the free plan has no room for, or one it keeps read-only.
    private var needsPro: Bool {
        switch sheet {
        case .pro: true
        case .vehicle(nil): !FreePlan.canAddVehicle(toExisting: vehicles.count, isPro: pro.isPro)
        default: vehicle.map { vehicles.isLocked($0, isPro: pro.isPro) } ?? false
        }
    }

    /// The vehicle the form is for.
    private var vehicle: Vehicle? {
        switch sheet {
        case .pro: nil
        case let .vehicle(vehicle): vehicle
        case let .odometer(vehicle), let .expense(vehicle), let .reminder(vehicle, _), let .document(vehicle, _, _): vehicle
        case let .editingRecord(record): record.vehicle
        case let .editingReminder(reminder), let .completing(reminder): reminder.vehicle
        case let .editingDocument(document), let .renewing(document): document.vehicle
        }
    }

    @ViewBuilder
    private var form: some View {
        switch sheet {
        case .pro:
            EmptyView()
        case let .vehicle(vehicle):
            VehicleEditor(vehicle: vehicle, onSave: onVehicleSave)
        case let .odometer(vehicle):
            OdometerEditor(vehicle: vehicle)
        case let .expense(vehicle):
            RecordEditor(vehicle: vehicle, currency: currency)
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
        }
    }
}
