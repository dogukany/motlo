//
//  Notifications.swift
//  motlo
//
//  Local notifications for tracked obligations. They are built from what is
//  stored and rescheduled whenever that changes, so an obligation that was
//  renewed, let go or deleted never fires.
//

import MotloData
import MotloDomain
import UserNotifications

/// A planned notification with its text resolved, so comparing two plans is
/// enough to know whether anything needs rescheduling.
struct ObligationNotification: Hashable {
    let id: String
    let vehicleID: UUID
    let title: String
    let body: String
    let date: Date
}

enum Notifications {
    static func plan(for vehicles: [Vehicle], at minutes: Int, now: Date = .now) -> [ObligationNotification] {
        let names = Dictionary(vehicles.map { ($0.id, $0.displayName) }, uniquingKeysWith: { first, _ in first })
        let obligations = Dictionary(vehicles.flatMap { $0.obligations ?? [] }.map { ($0.id, $0.name) },
                                     uniquingKeysWith: { first, _ in first })
        let due = vehicles.map { $0.dueSnapshot(now: now) }

        return NotificationPlan.plan(for: due, at: minutes, now: now).map { planned in
            ObligationNotification(
                id: planned.id,
                vehicleID: planned.vehicleID,
                title: ListFormatter.localizedString(byJoining: planned.obligationIDs.compactMap { obligations[$0] }),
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

    static func schedule(_ notifications: [ObligationNotification]) async {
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
