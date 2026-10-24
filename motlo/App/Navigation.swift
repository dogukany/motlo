//
//  Navigation.swift
//  motlo
//
//  How screens are pushed inside a tab: always by value. A stack that mixes
//  pushes by value with pushes by view puts them in the wrong order (a detail
//  opened from a list lands under the list), so every link names what it opens
//  and each tab's stack says once, here, which screen shows it.
//

import SwiftUI

/// The screens behind the Garage's cards, the Trips map and Settings' currency,
/// which are not a single record.
enum Route: Hashable {
    case documents(Vehicle)
    case reminders(Vehicle)
    case tripsMap(Vehicle)
    case currency
}

extension View {
    /// Every screen a tab's stack can push. Applied once, at the stack's root:
    /// details link to each other (a record to its trip, a document to its
    /// records), so every stack can show every detail.
    func pushDestinations() -> some View {
        navigationDestination(for: VehicleRecord.self) { RecordDetail(record: $0) }
            .navigationDestination(for: Document.self) { DocumentDetail(document: $0) }
            .navigationDestination(for: Reminder.self) { ReminderDetail(reminder: $0) }
            .navigationDestination(for: Trip.self) { TripDetail(trip: $0) }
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
                case let .tripsMap(vehicle): TripsMapScreen(trips: vehicle.sortedTrips.filter(\.isOnMap))
                case .currency: CurrencyPicker()
                }
            }
    }
}
