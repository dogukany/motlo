//
//  RootView.swift
//  motlo
//
//  The four tabs. Reminders are rescheduled from here whenever any vehicle's
//  due items change; widgets are refreshed when motlo goes to the background,
//  and their links land here.
//

import MotloData
import SwiftData
import SwiftUI
import WidgetKit

enum RootTab: String {
    case garage, history, documents, expenses
}

struct RootView: View {
    @Query private var vehicles: [Vehicle]
    @Environment(\.scenePhase) private var scenePhase
    /// Also set when a notification or a widget is opened.
    @AppStorage("selectedTab") private var tab = RootTab.garage
    @AppStorage("selectedVehicleID") private var selectedVehicleID = ""
    @AppStorage("reminderMinutes") private var reminderMinutes = 9 * 60
    @State private var showingPaywall = false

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
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { WidgetCenter.shared.reloadAllTimelines() }
        }
        .onOpenURL(perform: open)
        .sheet(isPresented: $showingPaywall) { PaywallView() }
    }

    /// `AppLink`s from the widgets.
    private func open(_ url: URL) {
        switch url.host() {
        case "pro":
            showingPaywall = true
        case "vehicle":
            selectedVehicleID = url.lastPathComponent
            tab = .garage
        default:
            break
        }
    }
}
