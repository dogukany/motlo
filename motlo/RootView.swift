//
//  RootView.swift
//  motlo
//
//  The four tabs. Reminders are rescheduled from here whenever any vehicle's
//  due items change.
//

import MotloData
import SwiftData
import SwiftUI

enum RootTab: String {
    case garage, history, documents, expenses
}

struct RootView: View {
    @Query private var vehicles: [Vehicle]
    /// Also set when a notification is opened.
    @AppStorage("selectedTab") private var tab = RootTab.garage
    @AppStorage("reminderMinutes") private var reminderMinutes = 9 * 60

    var body: some View {
        let notifications = Notifications.plan(for: vehicles, at: reminderMinutes)
        TabView(selection: $tab) {
            GarageView()
                .tabItem { Label("Garage", systemImage: "car.fill") }
                .tag(RootTab.garage)
            HistoryView()
                .tabItem { Label("History", systemImage: "clock.arrow.circlepath") }
                .tag(RootTab.history)
            DocumentsView()
                .tabItem { Label("Documents", systemImage: "doc.text.fill") }
                .tag(RootTab.documents)
            ExpensesView()
                .tabItem { Label("Expenses", systemImage: "chart.pie.fill") }
                .tag(RootTab.expenses)
        }
        .task(id: notifications) { await Notifications.schedule(notifications) }
    }
}
