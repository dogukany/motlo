//
//  Notifications.swift
//  motlo
//
//  Local notifications for dated reminders. They are built from what is stored
//  and rescheduled whenever that changes, so a reminder that was edited, met or
//  deleted never fires. Mileage-only reminders have no date to fire on; the
//  Garage warns about those instead.
//

import MotloData
import MotloDomain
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
    static func plan(for vehicles: [Vehicle], at minutes: Int, now: Date = .now) -> [ReminderNotification] {
        let snapshots = vehicles.flatMap { $0.openReminders.map(\.snapshot) }
        let names = Dictionary(vehicles.map { ($0.id, $0.displayName) }, uniquingKeysWith: { first, _ in first })
        let titles = Dictionary(vehicles.flatMap { $0.openReminders }.map { ($0.id, $0.snapshot.displayTitle) },
                                uniquingKeysWith: { first, _ in first })

        return NotificationPlan.plan(for: snapshots, now: now, minutes: minutes).map { planned in
            let subjects = planned.reminderIDs.compactMap { titles[$0] }.sorted()
            return ReminderNotification(
                id: planned.id,
                vehicleID: planned.vehicleID,
                title: ListFormatter.localizedString(byJoining: subjects),
                body: body(daysBefore: planned.daysBefore, vehicle: names[planned.vehicleID] ?? ""),
                date: planned.date)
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
        // Asks the first time there is actually something to remind about.
        _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])

        for notification in notifications where !Task.isCancelled {
            let content = UNMutableNotificationContent()
            content.title = notification.title
            content.body = notification.body
            content.sound = .default
            content.threadIdentifier = notification.vehicleID.uuidString
            content.userInfo = ["vehicleID": notification.vehicleID.uuidString]
            let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute],
                                                             from: notification.date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: notification.id, content: content, trigger: trigger))
        }
    }
}

/// Opening a notification brings its vehicle forward on the Garage tab.
/// Notifications are shown while motlo is open, too.
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let vehicleID = response.notification.request.content.userInfo["vehicleID"] as? String else { return }
        UserDefaults.standard.set(vehicleID, forKey: "selectedVehicleID")
        UserDefaults.standard.set(RootTab.garage.rawValue, forKey: "selectedTab")
    }
}
