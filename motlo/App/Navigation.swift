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
