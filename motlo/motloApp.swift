//
//  MotloApp.swift
//  motlo
//
//  Entry point: opens the store and shows the tabs. Everything that isn't a
//  screen lives in the MotloKit package.
//

import MotloData
import SwiftData
import SwiftUI
import UserNotifications

@main
struct MotloApp: App {
    private let container: ModelContainer
    private let notificationDelegate = NotificationDelegate()
    @State private var premium = PremiumStore()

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
                .environment(premium)
                .tint(.accentColor)
                .task { await premium.start() }
        }
        .modelContainer(container)
    }
}
