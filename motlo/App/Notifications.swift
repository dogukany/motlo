//
//  Notifications.swift
//  motlo
//
//  Local notifications for what is dated: the end of a current document that
//  asks for them, and an open reminder's due date. 30, 7 and 1 days before and on the day, at nine in the
//  morning, everything on one car due the same day in one notification. They
//  are rebuilt from what is stored whenever that changes, so a renewed, done or
//  deleted one never fires. A reminder due only by a reading has no date to
//  fire on; the Garage shows it. Notifications are scheduled on the phone.
//

import Foundation
import SwiftData
import SwiftUI
import UserNotifications

/// A planned notification with its text resolved, so comparing two plans is
/// enough to know whether anything needs rescheduling.
struct ReminderNotification: Hashable {
    let id: String
    let vehicleID: UUID
    let title: String
    let body: String
    let date: Date
}

enum Notifications {
    static func plan(for vehicles: [Vehicle], now: Date = .now) -> [ReminderNotification] {
        let names = Dictionary(vehicles.map { ($0.id, $0.displayName) }, uniquingKeysWith: { first, _ in first })
        var titles: [UUID: String] = [:]
        var items: [Due.Item] = []
        for vehicle in vehicles {
            for document in vehicle.currentDocuments where document.remindsBeforeExpiry {
                guard let end = document.validUntil else { continue }
                titles[document.id] = document.displayTitle
                items.append(Due.Item(id: document.id, vehicleID: vehicle.id, end: end))
            }
            for reminder in vehicle.openReminders {
                guard let date = reminder.dueDate else { continue }
                titles[reminder.id] = reminder.title
                items.append(Due.Item(id: reminder.id, vehicleID: vehicle.id, end: date))
            }
        }
        return Due.reminders(for: items, now: now).map { reminder in
            ReminderNotification(
                id: reminder.identifier,
                vehicleID: reminder.vehicleID,
                title: ListFormatter.localizedString(byJoining: reminder.itemIDs.compactMap { titles[$0] }),
                body: body(daysBefore: reminder.daysBefore, vehicle: names[reminder.vehicleID] ?? ""),
                date: reminder.date)
        }
    }

    private static func body(daysBefore days: Int, vehicle: String) -> String {
        switch days {
        case 0: String(localized: "Due today · \(vehicle)")
        case 1: String(localized: "Due tomorrow · \(vehicle)")
        default: String(localized: "\(days) days left · \(vehicle)")
        }
    }

    static func schedule(_ notifications: [ReminderNotification]) async {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard !notifications.isEmpty else { return }
        // Asked the first time there is something to remind about.
        _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])

        for notification in notifications where !Task.isCancelled {
            let content = UNMutableNotificationContent()
            content.title = notification.title
            content.body = notification.body
            content.sound = .default
            content.threadIdentifier = notification.vehicleID.uuidString
            content.userInfo = ["vehicleID": notification.vehicleID.uuidString]
            let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: notification.date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: notification.id, content: content, trigger: trigger))
        }
    }
}

/// Keeps the pending notifications in step with the store, from wherever it
/// sits in the app.
struct ReminderScheduler: ViewModifier {
    @Query private var vehicles: [Vehicle]

    func body(content: Content) -> some View {
        let plan = Notifications.plan(for: vehicles)
        content.task(id: plan) { await Notifications.schedule(plan) }
    }
}

/// Opening a notification brings its car forward on the Garage tab. They show
/// while motlo is open, too.
nonisolated final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    private let router: AppRouter

    init(router: AppRouter) {
        self.router = router
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let vehicleID = response.notification.request.content.userInfo["vehicleID"] as? String else { return }
        // The key behind the tabs' @AppStorage.
        UserDefaults.standard.set(vehicleID, forKey: "selectedVehicleID")
        let router = router
        await MainActor.run { router.tab = .garage }
    }
}
