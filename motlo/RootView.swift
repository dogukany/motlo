//
//  RootView.swift
//  motlo
//
//  The tabs: the Garage for the selected vehicle, Records for everything
//  written down for it, its Documents, and Settings.
//

import SwiftUI

enum RootTab: String {
    case garage, expenses, documents, settings
}

struct RootView: View {
    @AppStorage("selectedTab") private var tab = RootTab.garage

    var body: some View {
        if #available(iOS 18, *) {
            TabView(selection: $tab) {
                Tab("Garage", systemImage: "car.fill", value: RootTab.garage) { GarageView() }
                Tab("Records", systemImage: "list.bullet.rectangle", value: RootTab.expenses) { ExpensesView() }
                Tab("Documents", systemImage: "doc.text", value: RootTab.documents) { DocumentsView() }
                Tab("Settings", systemImage: "gearshape", value: RootTab.settings) { SettingsView() }
            }
        } else {
            TabView(selection: $tab) {
                GarageView()
                    .tabItem { Label("Garage", systemImage: "car.fill") }
                    .tag(RootTab.garage)
                ExpensesView()
                    .tabItem { Label("Records", systemImage: "list.bullet.rectangle") }
                    .tag(RootTab.expenses)
                DocumentsView()
                    .tabItem { Label("Documents", systemImage: "doc.text") }
                    .tag(RootTab.documents)
                SettingsView()
                    .tabItem { Label("Settings", systemImage: "gearshape") }
                    .tag(RootTab.settings)
            }
        }
    }
}
