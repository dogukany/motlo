import SwiftData
import SwiftUI

struct RootView: View {
    /// Owned by the app, which hands it to notifications too.
    @Bindable var router: AppRouter
    @AppStorage(PreferenceKey.selectedVehicleID) private var selectedVehicleID = ""
    @State private var search = ""
    @Environment(CloudImport.self) private var cloudImport
    @Environment(TripTracker.self) private var tripTracker
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<Trip> { $0.endedAt == nil }) private var tripsUnderWay: [Trip]

    var body: some View {
        TabView(selection: $router.tab) {
            Tab("Garage", systemImage: "car", value: AppRouter.Tab.garage) { GarageView() }
            Tab("Records", systemImage: "doc.text", value: AppRouter.Tab.records) { RecordsView() }
            Tab("Trips", systemImage: "map", value: AppRouter.Tab.trips) { TripsView() }
            Tab("Settings", systemImage: "gearshape", value: AppRouter.Tab.settings) { SettingsView() }
            // On the tab, not the TabView: there the field shows in every tab's bar.
            Tab(value: AppRouter.Tab.search, role: .search) {
                SearchView(text: $search)
                    .searchable(text: $search, prompt: Text("Records, documents, reminders"))
            }
        }
        .searchTabActivation()
        // Just above the tab bar, where Photos says it is syncing: clear of
        // every bar's buttons and a long car name.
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
        // would otherwise take on the bar's dark appearance. Over a full
        // screen, the full screen shows it: one presenter can't show two.
        .sheet(item: router.cover == nil ? $router.sheet : .constant(nil)) { sheet in
            EditorSheetView(sheet: sheet) { selectedVehicleID = $0.id.uuidString }
        }
        .fullScreenCover(item: $router.cover) { cover in
            NavigationStack {
                switch cover {
                case let .liveTrip(trip): LiveTripView(trip: trip)
                case let .tripMap(trip): TripFullMap(trip: trip)
                }
            }
            .sheet(item: $router.sheet) { sheet in
                EditorSheetView(sheet: sheet) { selectedVehicleID = $0.id.uuidString }
            }
        }
        .environment(router)
        .task { tripTracker.resume(from: tripsUnderWay, in: context) }
    }
}

private extension View {
    /// iOS 27 otherwise keeps Search in the bar, with a field in the navigation bar.
    @ViewBuilder
    func searchTabActivation() -> some View {
        if #available(iOS 27, *) {
            tabViewSearchActivation(.searchTabSelection)
        } else {
            self
        }
    }
}

/// While the owner's data first comes down from iCloud on a new phone.
private struct SyncPill: View {
    var body: some View {
        HStack(spacing: 6) {
            ProgressView().controlSize(.mini)
            Text("Syncing from iCloud")
                .font(.caption.weight(.semibold))
        }
        .foregroundStyle(Color.inkMuted)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.surface, in: .capsule)
        .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
        .accessibilityElement(children: .combine)
    }
}
