import Foundation
import MotloKit
import SwiftData
import SwiftUI
import UserNotifications

enum Notifications {
    /// One notification: everything on one car due the same day, `daysBefore`
    /// ahead. It carries its words, so comparing two plans is enough to know
    /// whether anything needs rescheduling.
    struct Planned: Hashable {
        let id: String
        let vehicleID: UUID
        let vehicleName: String
        let daysBefore: Int
        let date: Date
        var titles: [String] = []
    }

    private static let daysBefore = [30, 7, 1, 0]
    private static let hour = 9
    /// iOS keeps 64 pending notifications per app; only the nearest are scheduled.
    private static let limit = 64

    /// Nearest first; moments already passed are skipped.
    static func plan(for vehicles: [Vehicle], now: Date = .now) -> [Planned] {
        let calendar = Calendar.current
        var plans: [String: Planned] = [:]
        for vehicle in vehicles {
            for item in vehicle.upcoming {
                for days in daysBefore {
                    guard let day = calendar.date(byAdding: .day, value: -days, to: calendar.startOfDay(for: item.date)),
                          let date = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day),
                          date > now
                    else { continue }
                    let id = "\(vehicle.id.uuidString)-\(days)-\(Int(date.timeIntervalSinceReferenceDate))"
                    plans[id, default: Planned(id: id, vehicleID: vehicle.id, vehicleName: vehicle.displayName,
                                               daysBefore: days, date: date)].titles.append(item.title)
                }
            }
        }
        return Array(plans.values.sorted { ($0.date, $0.id) < ($1.date, $1.id) }.prefix(limit))
    }

    private static func body(_ notification: Planned) -> String {
        let vehicle = notification.vehicleName
        return switch notification.daysBefore {
        case 0: String(localized: "Due today · \(vehicle)")
        case 1: String(localized: "Due tomorrow · \(vehicle)")
        default: String(localized: "\(notification.daysBefore) days left · \(vehicle)")
        }
    }

    static func schedule(_ notifications: [Planned]) async {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        guard !notifications.isEmpty else { return }
        // Asked the first time there is something to remind about.
        _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])

        for notification in notifications where !Task.isCancelled {
            let content = UNMutableNotificationContent()
            content.title = ListFormatter.localizedString(byJoining: notification.titles)
            content.body = body(notification)
            content.sound = .default
            content.threadIdentifier = notification.vehicleID.uuidString
            content.userInfo = ["vehicleID": notification.vehicleID.uuidString]
            let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: notification.date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: notification.id, content: content, trigger: trigger))
        }
    }
}

extension Notifications {
    /// Rebuilt whenever the store changes, so a renewed, done or deleted one
    /// never fires; and on coming back to the front, since what iCloud brings
    /// in while motlo is in the background redraws nothing.
    struct Scheduler: ViewModifier {
        @Query private var vehicles: [Vehicle]
        @Environment(\.scenePhase) private var scenePhase

        func body(content: Content) -> some View {
            let plan = Notifications.plan(for: vehicles)
            content
                .task(id: plan) { await Notifications.schedule(plan) }
                .onChange(of: scenePhase) {
                    if scenePhase == .active { Task { await Notifications.schedule(plan) } }
                }
        }
    }
}

extension Notifications {
    /// Opening one brings its car forward on the Garage tab.
    nonisolated final class Delegate: NSObject, UNUserNotificationCenterDelegate {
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
            UserDefaults.standard.set(vehicleID, forKey: PreferenceKey.selectedVehicleID)
            let router = router
            await MainActor.run { router.tab = .garage }
        }
    }
}
