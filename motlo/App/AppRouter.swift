import Foundation
import Observation
import SwiftData
import SwiftUI

@Observable
final class AppRouter {
    enum Tab: String {
        case garage, records, settings, search
    }

    /// Kept for the next launch.
    var tab: Tab {
        didSet { UserDefaults.standard.set(tab.rawValue, forKey: PreferenceKey.selectedTab) }
    }

    /// The form shown over the tabs, or nil.
    var sheet: Sheet?

    init() {
        tab = UserDefaults.standard.string(forKey: PreferenceKey.selectedTab).flatMap(Tab.init) ?? .garage
    }

    /// Every form in the app: adding or editing a vehicle, a record, a
    /// reminder or a document, and the steps that move one on; and motlo Pro.
    enum Sheet: Identifiable {
        case pro

        case vehicle(Vehicle?)
        case odometer(Vehicle)

        /// Something paid or done; what it cost is optional.
        case expense(Vehicle)
        case editingRecord(VehicleRecord)

        case reminder(Vehicle, ReminderKind)
        case editingReminder(Reminder)
        /// Writing down that a reminder was done, which moves it on.
        case completing(Reminder)
        /// A new document of this kind.
        case document(Vehicle, DocumentKind)
        case editingDocument(Document)
        /// The next period of a document, and the record of it.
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
            case let .completing(reminder): "completing-\(reminder.id)"
            case let .document(vehicle, kind): "document-\(vehicle.id)-\(kind.rawValue)"
            case let .editingDocument(document): "document-\(document.id)"
            case let .renewing(document): "renewing-\(document.id)"
            }
        }
    }
}

/// The screens that are not one record, document or reminder: behind the
/// Garage's cards (the report is Pro) and Settings' currency.
enum Route: Hashable {
    case documents(Vehicle)
    case reminders(Vehicle)
    case report(Vehicle)
    case currency
}

extension View {
    /// Every screen a tab's stack can push. Applied once, at the stack's root:
    /// details link to each other (a record to its document, a document to its
    /// records), so every stack can show every detail.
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
                case let .documents(vehicle): DocumentsList(vehicle: vehicle)
                case let .reminders(vehicle): RemindersList(vehicle: vehicle)
                case let .report(vehicle): ReportView(vehicle: vehicle)
                case .currency: CurrencyPicker()
                }
            }
    }
}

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
        case let .odometer(vehicle), let .expense(vehicle), let .reminder(vehicle, _), let .document(vehicle, _): vehicle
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
        case let .document(vehicle, kind):
            DocumentEditor(vehicle: vehicle, kind: kind)
        case let .editingDocument(document):
            if let vehicle = document.vehicle { DocumentEditor(vehicle: vehicle, document: document, mode: .edit) }
        case let .renewing(document):
            if let vehicle = document.vehicle { DocumentEditor(vehicle: vehicle, document: document, mode: .renew) }
        }
    }
}
