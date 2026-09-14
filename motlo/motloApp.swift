//
//  motloApp.swift
//  motlo
//
//  Created by Doğukan Yıldız on 14.09.2026.
//

import SwiftUI
import SwiftData

@main
struct motloApp: App {
    var sharedModelContainer: ModelContainer = {
        // Şema v1 (Vehicle, ServiceRecord, …) ayrı bir Faz 0 adımında eklenecek.
        let schema = Schema([])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            RootTabView()
        }
        .modelContainer(sharedModelContainer)
    }
}
