import Foundation
import Observation
import SwiftData
import SwiftUI

/// The tab that is up, the form shown over the tabs and the full screen over
/// them. One `sheet` drives a single `.sheet(item:)` in `RootView`, so every
/// form opens the same way; one `cover` does the same for full screens.
@Observable
final class AppRouter {
    enum Tab: String {
        case garage, records, trips, settings, search
    }

    var tab: Tab {
        didSet { UserDefaults.standard.set(tab.rawValue, forKey: PreferenceKey.selectedTab) }
    }

    var sheet: Sheet?
    var cover: Cover?

    init() {
        tab = UserDefaults.standard.string(forKey: PreferenceKey.selectedTab).flatMap(Tab.init) ?? .garage
    }

    enum Sheet: Identifiable {
        case pro
        case vehicle(Vehicle?)
        case odometer(Vehicle)
        /// With a trip when added from it; the form shows the choice and it can be taken off.
        case expense(Vehicle, trip: Trip? = nil)
        case editingRecord(VehicleRecord)
        case reminder(Vehicle, ReminderKind)
        case editingReminder(Reminder)
        case document(Vehicle, DocumentKind)
        case editingDocument(Document)
        case renewing(Document)
        case startingTrip(Vehicle)
        case pastTrip(Vehicle)
        case editingTrip(Trip)
        case endingTrip(Trip)

        var id: String {
            switch self {
            case .pro: "pro"
            case let .vehicle(vehicle): "vehicle-\(vehicle?.id.uuidString ?? "new")"
            case let .odometer(vehicle): "odometer-\(vehicle.id)"
            case let .expense(vehicle, trip): "expense-\(vehicle.id)-\(trip?.id.uuidString ?? "")"
            case let .editingRecord(record): "record-\(record.id)"
            case let .reminder(vehicle, kind): "reminder-\(vehicle.id)-\(kind.rawValue)"
            case let .editingReminder(reminder): "reminder-\(reminder.id)"
            case let .document(vehicle, kind): "document-\(vehicle.id)-\(kind.rawValue)"
            case let .editingDocument(document): "document-\(document.id)"
            case let .renewing(document): "renewing-\(document.id)"
            case let .startingTrip(vehicle): "starting-trip-\(vehicle.id)"
            case let .pastTrip(vehicle): "past-trip-\(vehicle.id)"
            case let .editingTrip(trip): "trip-\(trip.id)"
            case let .endingTrip(trip): "ending-trip-\(trip.id)"
            }
        }
    }
}

/// A map over the tabs, as GPS trackers show one: pushed, SwiftUI's hidden
/// tab bar jumps back into place on the way out.
enum Cover: Identifiable {
    case liveTrip(Trip)
    case tripMap(Trip)

    var id: String {
        switch self {
        case let .liveTrip(trip): "live-\(trip.id)"
        case let .tripMap(trip): "map-\(trip.id)"
        }
    }
}

/// Pushed screens that aren't one record, document or reminder.
enum Route: Hashable {
    case documents(Vehicle)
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
            // The same trip is live while under way and its record once ended.
            .navigationDestination(for: Trip.self) { trip in
                TripDetail(trip: trip)
            }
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

/// The form for each sheet. The free plan is enforced here, in one place: a
/// second vehicle, a fourth open reminder, or any form for a vehicle it keeps
/// read-only, shows motlo Pro instead.
struct EditorSheetView: View {
    let sheet: AppRouter.Sheet
    let onVehicleAdd: (Vehicle) -> Void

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
        case let .odometer(vehicle), let .expense(vehicle, _), let .reminder(vehicle, _), let .document(vehicle, _),
             let .startingTrip(vehicle), let .pastTrip(vehicle): vehicle
        case let .editingRecord(record): record.vehicle
        case let .editingReminder(reminder): reminder.vehicle
        case let .editingDocument(document), let .renewing(document): document.vehicle
        case let .editingTrip(trip), let .endingTrip(trip): trip.vehicle
        }
    }

    /// Shows nothing once its vehicle is gone.
    @ViewBuilder
    private var form: some View {
        switch sheet {
        case .pro:
            EmptyView()
        case let .vehicle(vehicle):
            VehicleEditor(vehicle: vehicle, onAdd: onVehicleAdd)
        case let .odometer(vehicle):
            OdometerEditor(vehicle: vehicle)
        case let .expense(vehicle, trip):
            RecordEditor(vehicle: vehicle, trip: trip, currency: currency)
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
        case let .startingTrip(vehicle):
            TripEditor(vehicle: vehicle, mode: .start)
        case let .pastTrip(vehicle):
            TripEditor(vehicle: vehicle, mode: .past)
        case let .editingTrip(trip):
            if let vehicle = trip.vehicle { TripEditor(vehicle: vehicle, trip: trip, mode: .edit) }
        case let .endingTrip(trip):
            if let vehicle = trip.vehicle { TripEndEditor(vehicle: vehicle, trip: trip) }
        }
    }
}
