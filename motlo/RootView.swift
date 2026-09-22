//
//  RootView.swift
//  motlo
//
//  The four tabs, and the one place notifications are kept in step with the
//  reminders that are actually stored.
//

import MotloData
import SwiftData
import SwiftUI

enum RootTab: String {
    case garage, history, expenses, documents, settings
}

struct RootView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage("selectedTab") private var tab = RootTab.garage
    @AppStorage("reminderMinutes") private var reminderMinutes = 9 * 60

    var body: some View {
        let notifications = Notifications.plan(for: vehicles, at: reminderMinutes)
        TabView(selection: $tab) {
            GarageView()
                .tabItem { Label("Garage", systemImage: "car.fill") }
                .tag(RootTab.garage)
            HistoryView()
                .tabItem { Label("History", systemImage: "clock.fill") }
                .tag(RootTab.history)
            ExpensesView()
                .tabItem { Label("Expenses", systemImage: "chart.pie.fill") }
                .tag(RootTab.expenses)
            DocumentsView()
                .tabItem { Label("Documents", systemImage: "doc.text.fill") }
                .tag(RootTab.documents)
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
                .tag(RootTab.settings)
        }
        // Rescheduled whenever a reminder, a date or the reminder time changes.
        .task(id: notifications) { await Notifications.schedule(notifications) }
    }
}

/// The vehicle a tab shows: the stored one, or the first in the garage.
extension Array where Element == Vehicle {
    func selected(_ id: String) -> Vehicle? {
        first { $0.id.uuidString == id } ?? first
    }
}
