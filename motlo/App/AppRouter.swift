//
//  AppRouter.swift
//  motlo
//
//  What is shown over the screens: the tab that is up and the form open as a
//  sheet. One `sheet` drives a single `.sheet(item:)` in `RootView`, so every
//  form opens the same way and two can never fight; an opened notification
//  goes through here too.
//

import Foundation
import Observation

enum RootTab: String {
    case garage, records, trips, settings, search
}

@Observable
final class AppRouter {
    /// Kept for the next launch.
    var tab: RootTab {
        didSet { UserDefaults.standard.set(tab.rawValue, forKey: Self.tabKey) }
    }

    /// The form shown over the tabs, or nil.
    var sheet: Sheet?

    private static let tabKey = "selectedTab"

    init() {
        tab = UserDefaults.standard.string(forKey: Self.tabKey).flatMap(RootTab.init) ?? .garage
    }

    /// Every form in the app: adding or editing a vehicle, a record, a
    /// reminder, a document or a trip, and the steps that move one on.
    enum Sheet: Identifiable {
        case vehicle(Vehicle?)
        case odometer(Vehicle)

        /// Something paid: the amount is required.
        case expense(Vehicle)
        /// Something paid on the way, for a trip under way or not.
        case tripExpense(Trip)
        /// A service done: what it cost is optional.
        case maintenance(Vehicle)
        case editingRecord(VehicleRecord)

        case reminder(Vehicle, ReminderKind)
        case editingReminder(Reminder)
        /// Writing down that a reminder was done, which moves it on.
        case completing(Reminder)

        case document(Vehicle, DocumentKind)
        case editingDocument(Document)
        /// The next period of a document, and the record of it.
        case renewing(Document)

        case trip(Vehicle)
        case editingTrip(Trip)
        case endingTrip(Trip)

        var id: String {
            switch self {
            case let .vehicle(vehicle): "vehicle-\(vehicle?.id.uuidString ?? "new")"
            case let .odometer(vehicle): "odometer-\(vehicle.id)"
            case let .expense(vehicle): "expense-\(vehicle.id)"
            case let .tripExpense(trip): "trip-expense-\(trip.id)"
            case let .maintenance(vehicle): "maintenance-\(vehicle.id)"
            case let .editingRecord(record): "record-\(record.id)"
            case let .reminder(vehicle, kind): "reminder-\(vehicle.id)-\(kind.rawValue)"
            case let .editingReminder(reminder): "reminder-\(reminder.id)"
            case let .completing(reminder): "completing-\(reminder.id)"
            case let .document(vehicle, kind): "document-\(vehicle.id)-\(kind.rawValue)"
            case let .editingDocument(document): "document-\(document.id)"
            case let .renewing(document): "renewing-\(document.id)"
            case let .trip(vehicle): "trip-\(vehicle.id)"
            case let .editingTrip(trip): "trip-\(trip.id)"
            case let .endingTrip(trip): "ending-\(trip.id)"
            }
        }
    }
}
