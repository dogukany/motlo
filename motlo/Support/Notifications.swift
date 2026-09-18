//
//  Notifications.swift
//  motlo
//
//  Local notifications from each vehicle's reminders. They are rescheduled
//  whenever the reminders change; iOS asks for permission the first time there
//  is something to remind.
//

import MotloData
import MotloDomain
import UserNotifications

/// A reminder as its notification reads.
struct ReminderNotification: Hashable {
    let id: String
    let vehicleID: UUID
    let title: String
    let body: String
    let date: Date
}

enum Notifications {
    /// iOS keeps up to 64 pending notifications per app; the nearest ones are scheduled.
    private static let limit = 64

    /// What is due together on a vehicle, such as the parts of one service, shares a notification.
    /// `minutes` is the time of day, after midnight.
    static func plan(for vehicles: [Vehicle], at minutes: Int, now: Date = .now) -> [ReminderNotification] {
        let notifications = vehicles.flatMap { vehicle in
            let reminders = vehicle.dueItems(now: now).flatMap {
                $0.reminders(now: now, hour: minutes / 60, minute: minutes % 60)
            }
            return Dictionary(grouping: reminders) { "\($0.daysBefore)-\($0.date.timeIntervalSinceReferenceDate)" }
                .map { key, reminders in
                    let days = reminders[0].daysBefore
                    let titles = reminders.map { String(localized: $0.subject.title) }.sorted()
                    return ReminderNotification(
                        id: "\(vehicle.id)-\(key)",
                        vehicleID: vehicle.id,
                        title: ListFormatter.localizedString(byJoining: titles),
                        body: reminders.allSatisfy(\.isEstimate)
                            ? String(localized: "About \(days) days left · \(vehicle.displayName)")
                            : String(localized: "\(days) days left · \(vehicle.displayName)"),
                        date: reminders[0].date)
                }
        }
        return Array(notifications.sorted { ($0.date, $0.id) < ($1.date, $1.id) }.prefix(limit))
    }

    static func schedule(_ notifications: [ReminderNotification]) async {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard !notifications.isEmpty else { return }
        // Prompts only the first time.
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
        for notification in notifications where !Task.isCancelled {
            let content = UNMutableNotificationContent()
            content.title = notification.title
            content.body = notification.body
            content.sound = .default
            content.threadIdentifier = notification.vehicleID.uuidString
            content.userInfo = ["vehicleID": notification.vehicleID.uuidString]
            let date = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: notification.date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: date, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: notification.id, content: content, trigger: trigger))
        }
    }
}

/// Opening a notification shows its vehicle on the Garage tab. Notifications also
/// appear while motlo is open.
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
