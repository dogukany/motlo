//
//  MotloApp.swift
//  motlo
//
//  Entry point: Pro first, because whether the store syncs depends on it, then
//  the store, then the tabs. Everything that isn't a screen lives in MotloKit.
//

import SwiftUI

@main
struct MotloApp: App {
    @State private var premium = PremiumStore()

    var body: some Scene {
        WindowGroup {
            StoreHost { RootView() }
                .environment(premium)
                .task { await premium.start() }
        }
    }
}
