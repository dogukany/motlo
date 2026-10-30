import Foundation
import Observation
import SwiftData
import SwiftUI

/// The tab that is up and the form shown over the tabs. One `sheet` drives a
/// single `.sheet(item:)` in `RootView`, so every form opens the same way.
@Observable
final class AppRouter {
    enum Tab: String {
        case garage, records, documents, settings, search
    }

    var tab: Tab {
        didSet { UserDefaults.standard.set(tab.rawValue, forKey: PreferenceKey.selectedTab) }
    }

    var sheet: Sheet?

    init() {
        tab = UserDefaults.standard.string(forKey: PreferenceKey.selectedTab).flatMap(Tab.init) ?? .garage
    }

    enum Sheet: Identifiable {
        case pro
        case vehicle(Vehicle?)
        case odometer(Vehicle)
        case expense(Vehicle)
        case editingRecord(VehicleRecord)
        case reminder(Vehicle, ReminderKind)
        case editingReminder(Reminder)
        case document(Vehicle, DocumentKind)
        case editingDocument(Document)
        case renewing(Document)

        var id: String {
            switch self {
            case .pro: "pro"
            case let .vehicle(vehicle): "vehicle-\(vehicle?.id.uuidString ?? "new")"
            case let .odometer(vehicle): "odometer-\(vehicle.id)"
            case let .expense(vehicle): "expense-\(vehicle.id)"
            case let .editingRecord(record): "record-\(record.id)"
            case let .reminder(vehicle, kind): "reminder-\(vehicle.id)-\(kind.rawValue)"
            case let .editingReminder(reminder): "reminder-\(reminder.id)"
            case let .document(vehicle, kind): "document-\(vehicle.id)-\(kind.rawValue)"
            case let .editingDocument(document): "document-\(document.id)"
            case let .renewing(document): "renewing-\(document.id)"
            }
        }
    }
}

/// Pushed screens that aren't one record, document or reminder.
enum Route: Hashable {
    case reminders(Vehicle)
    case report(Vehicle)
    case currency
}

extension View {
    /// Applied once at each tab stack's root. Screens are pushed only by value:
    /// a stack that mixes value and view pushes shows them in the wrong order.
    func pushDestinations() -> some View {
        navigationDestination(for: VehicleRecord.self) { RecordDetail(record: $0) }
            .navigationDestination(for: Document.self) { DocumentDetail(document: $0) }
            .navigationDestination(for: Reminder.self) { ReminderDetail(reminder: $0) }
            .navigationDestination(for: UpcomingItem.self) { item in
                switch item {
                case let .document(document): DocumentDetail(document: document)
                case let .reminder(reminder): ReminderDetail(reminder: reminder)
                }
            }
            .navigationDestination(for: Route.self) { route in
                switch route {
                case let .reminders(vehicle): RemindersList(vehicle: vehicle)
                case let .report(vehicle): ReportView(vehicle: vehicle)
                case .currency: CurrencyPicker()
                }
            }
    }
}

/// The form for each sheet. The free plan is enforced here, in one place: a
/// second vehicle, a fourth open reminder, or any form for a vehicle it keeps
/// read-only, shows motlo Pro instead.
struct EditorSheetView: View {
    let sheet: AppRouter.Sheet

    @Environment(\.currency) private var currency
    @Environment(ProStore.self) private var pro
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]

    var body: some View {
        if needsPro {
            // Reached from a form, the form takes its place once Pro is on.
            PaywallView(closesOnUnlock: isProSheet)
        } else {
            form
        }
    }

    private var isProSheet: Bool {
        if case .pro = sheet { true } else { false }
    }

    private var needsPro: Bool {
        switch sheet {
        case .pro: true
        case .vehicle(nil): !FreePlan.canAddVehicle(toExisting: vehicles.count, isPro: pro.isPro)
        case .reminder: !FreePlan.canAddReminder(toOpen: vehicles.openReminderCount, isPro: pro.isPro) || vehicleIsLocked
        // A done one-off set to repeat is open again, as "Not Done Yet" makes it.
        case let .editingReminder(reminder) where !reminder.isOpen:
            !FreePlan.canAddReminder(toOpen: vehicles.openReminderCount, isPro: pro.isPro) || vehicleIsLocked
        default: vehicleIsLocked
        }
    }

    private var vehicleIsLocked: Bool {
        vehicle.map { vehicles.isLocked($0, isPro: pro.isPro) } ?? false
    }

    private var vehicle: Vehicle? {
        switch sheet {
        case .pro: nil
        case let .vehicle(vehicle): vehicle
        case let .odometer(vehicle), let .expense(vehicle), let .reminder(vehicle, _), let .document(vehicle, _): vehicle
        case let .editingRecord(record): record.vehicle
        case let .editingReminder(reminder): reminder.vehicle
        case let .editingDocument(document), let .renewing(document): document.vehicle
        }
    }

    /// Shows nothing once its vehicle is gone.
    @ViewBuilder
    private var form: some View {
        switch sheet {
        case .pro:
            EmptyView()
        case let .vehicle(vehicle):
            VehicleEditor(vehicle: vehicle)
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
        case let .document(vehicle, kind):
            DocumentEditor(vehicle: vehicle, kind: kind)
        case let .editingDocument(document):
            if let vehicle = document.vehicle { DocumentEditor(vehicle: vehicle, document: document, mode: .edit) }
        case let .renewing(document):
            if let vehicle = document.vehicle { DocumentEditor(vehicle: vehicle, document: document, mode: .renew) }
        }
    }
}
