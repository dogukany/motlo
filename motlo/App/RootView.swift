//
//  RootView.swift
//  motlo
//
//  The tabs: the Garage for the selected vehicle (with its documents),
//  Records for everything written down for it, its Trips, Settings, and Search
//  over everything. Search is the tab bar's own: on
//  iOS 26 it stands apart from the bar and turns into the field when chosen.
//  The forms the tabs open are shown over them, from here.
//

import SwiftUI

struct RootView: View {
    /// Owned by the app, which hands it to notifications too.
    @Bindable var router: AppRouter
    @AppStorage("selectedVehicleID") private var selectedVehicleID = ""
    @State private var search = ""

    var body: some View {
        TabView(selection: $router.tab) {
            // One family, filled in the bar: a car, a page, an arrow, a gear.
            Tab("Garage", systemImage: "car", value: RootTab.garage) { GarageView() }
            Tab("Records", systemImage: "doc.text", value: RootTab.records) { RecordsView() }
            Tab("Trips", systemImage: "location", value: RootTab.trips) { TripsView() }
            Tab("Settings", systemImage: "gearshape", value: RootTab.settings) { SettingsView() }
            // On the tab itself, not the TabView: there the field shows in
            // every tab's navigation bar.
            Tab(value: RootTab.search, role: .search) {
                SearchView(text: $search)
                    .searchable(text: $search, prompt: Text("Trips, records, documents"))
            }
        }
        .searchTabActivation()
        // From here, over the tabs: a form opened from the Garage's blue bar
        // would otherwise take on the bar's dark appearance.
        .sheet(item: $router.sheet) { sheet in
            EditorSheetView(sheet: sheet) { selectedVehicleID = $0.id.uuidString }
        }
        .environment(router)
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
