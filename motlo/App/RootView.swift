//
//  RootView.swift
//  motlo
//
//  The tabs: the Garage for the selected vehicle (with its documents),
//  Records for everything written down for it, Settings, and Search over
//  everything. Search is the tab bar's own: on iOS 26 it stands apart from the
//  bar and turns into the field when chosen.
//  The forms the tabs open are shown over them, from here, and while the
//  owner's data first comes down from iCloud, a small pill above the tab bar
//  says so on every tab (`CloudImport`, `SyncPill`). On the first launch,
//  over everything, the onboarding and then motlo Pro; not for someone who
//  already has a car or Pro here.
//

import SwiftData
import SwiftUI

struct RootView: View {
    /// Owned by the app, which hands it to notifications too.
    @Bindable var router: AppRouter
    @AppStorage(PreferenceKey.selectedVehicleID) private var selectedVehicleID = ""
    @State private var search = ""
    @AppStorage(PreferenceKey.onboardingDone) private var onboardingDone = false
    @State private var showsOnboarding = false
    @Query private var vehicles: [Vehicle]
    @Environment(CloudImport.self) private var cloudImport
    @Environment(ProStore.self) private var pro

    var body: some View {
        TabView(selection: $router.tab) {
            // One family, filled in the bar: a car, a page, a gear.
            Tab("Garage", systemImage: "car", value: RootTab.garage) { GarageView() }
            Tab("Records", systemImage: "doc.text", value: RootTab.records) { RecordsView() }
            Tab("Settings", systemImage: "gearshape", value: RootTab.settings) { SettingsView() }
            // On the tab itself, not the TabView: there the field shows in
            // every tab's navigation bar.
            Tab(value: RootTab.search, role: .search) {
                SearchView(text: $search)
                    .searchable(text: $search, prompt: Text("Records, documents, reminders"))
            }
        }
        .searchTabActivation()
        // Just above the tab bar, where Photos says it is syncing: clear of
        // every bar's buttons and a long car name, and nothing moves for it.
        .overlay(alignment: .bottom) {
            if cloudImport.isWaiting {
                SyncPill()
                    .padding(.bottom, 72)
                    .transition(.opacity)
                    .allowsHitTesting(false)
            }
        }
        .animation(.default, value: cloudImport.isWaiting)
        // From here, over the tabs: a form opened from the Garage's blue bar
        // would otherwise take on the bar's dark appearance.
        .sheet(item: $router.sheet) { sheet in
            EditorSheetView(sheet: sheet) { selectedVehicleID = $0.id.uuidString }
        }
        .fullScreenCover(isPresented: $showsOnboarding) {
            onboardingDone = true
        } content: {
            OnboardingView()
        }
        .onAppear(perform: offerOnboarding)
        .environment(router)
    }

    /// Once per device, and only to someone new: no car here and no Pro.
    private func offerOnboarding() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--onboarding") {
            showsOnboarding = true
            return
        }
        #endif
        guard !onboardingDone else { return }
        if vehicles.isEmpty && !pro.isPro {
            showsOnboarding = true
        } else {
            onboardingDone = true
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
