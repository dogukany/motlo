//
//  MotloApp.swift
//  motlo
//
//  Entry point: opens the store on this device, shows the two tabs and keeps
//  the reminders in step with it.
//

import SwiftData
import SwiftUI
import UserNotifications

@main
struct MotloApp: App {
    private let container: ModelContainer
    /// Held here: the notification centre keeps only a weak reference.
    private let notificationDelegate = NotificationDelegate()

    init() {
        do {
            container = try MotloStore.container()
        } catch {
            // Without the store there is nothing meaningful to show.
            fatalError("motlo: data store could not be opened: \(error)")
        }
        UNUserNotificationCenter.current().delegate = notificationDelegate
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .modifier(ReminderScheduler())
        }
        .modelContainer(container)
    }
}
