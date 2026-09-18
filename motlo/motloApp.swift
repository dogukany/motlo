//
//  MotloApp.swift
//  motlo
//
//  Entry point: opens the data store and shows the root view. Business rules
//  and models live in the MotloKit package.
//

import MotloData
import SwiftData
import SwiftUI
import UserNotifications

@main
struct MotloApp: App {
    private let container: ModelContainer
    private let notificationDelegate = NotificationDelegate()

    init() {
        do {
            container = try MotloStore.container()
        } catch {
            // Without the store there is nothing meaningful to show.
            fatalError("motlo: data store could not be opened: \(error)")
        }
        // Set before launch finishes, so opening motlo from a notification is handled too.
        UNUserNotificationCenter.current().delegate = notificationDelegate
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(container)
    }
}
