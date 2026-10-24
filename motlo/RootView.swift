//
//  RootView.swift
//  motlo
//
//  The tabs: the Garage for the selected vehicle (with its documents),
//  Records for everything written down for it, its Trips, Settings, and Search
//  over everything. Search is the tab bar's own: on
//  iOS 26 it stands apart from the bar and turns into the field when chosen.
//

import SwiftUI

enum RootTab: String {
    case garage, expenses, trips, settings, search
}

struct RootView: View {
    @AppStorage("selectedTab") private var tab = RootTab.garage
    @State private var search = ""

    var body: some View {
        if #available(iOS 18, *) {
            TabView(selection: $tab) {
                // One family, filled in the bar: a car, a page, an arrow, a gear.
                Tab("Garage", systemImage: "car", value: RootTab.garage) { GarageView() }
                Tab("Records", systemImage: "doc.text", value: RootTab.expenses) { ExpensesView() }
                Tab("Trips", systemImage: "location", value: RootTab.trips) { TripsView() }
                Tab("Settings", systemImage: "gearshape", value: RootTab.settings) { SettingsView() }
                // On the tab itself, not the TabView: there the field shows in
                // every tab's navigation bar.
                Tab(value: RootTab.search, role: .search) {
                    SearchView(text: $search)
                        .searchable(text: $search, prompt: Text("Trips, expenses, policies"))
                }
            }
            .searchTabActivation()
        } else {
            TabView(selection: $tab) {
                GarageView()
                    .tabItem { Label("Garage", systemImage: "car") }
                    .tag(RootTab.garage)
                ExpensesView()
                    .tabItem { Label("Records", systemImage: "doc.text") }
                    .tag(RootTab.expenses)
                TripsView()
                    .tabItem { Label("Trips", systemImage: "location") }
                    .tag(RootTab.trips)
                SettingsView()
                    .tabItem { Label("Settings", systemImage: "gearshape") }
                    .tag(RootTab.settings)
                SearchView(text: $search)
                    .searchable(text: $search, prompt: Text("Trips, expenses, policies"))
                    .tabItem { Label("Search", systemImage: "magnifyingglass") }
                    .tag(RootTab.search)
            }
        }
    }
}

private extension View {
    /// iOS 27 keeps Search in the bar, with a field in the navigation bar,
    /// unless choosing the tab is what starts the search.
    @ViewBuilder
    func searchTabActivation() -> some View {
        if #available(iOS 27, *) {
            tabViewSearchActivation(.searchTabSelection)
        } else {
            self
        }
    }
}
