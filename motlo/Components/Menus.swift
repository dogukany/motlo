import SwiftData
import SwiftUI

/// The same + everywhere; it only adds. Renewing is done from the document itself.
struct AddMenu<MenuLabel: View>: View {
    let vehicle: Vehicle
    @ViewBuilder let label: MenuLabel

    @Environment(AppRouter.self) private var router

    var body: some View {
        Menu {
            Button("Expense", systemImage: "creditcard") { router.sheet = .expense(vehicle) }
            Button("Odometer", systemImage: "gauge.with.dots.needle.33percent") { router.sheet = .odometer(vehicle) }
            Section {
                NewDocumentButtons(vehicle: vehicle)
            }
            Section("Remind Me") {
                NewReminderButtons(vehicle: vehicle)
            }
        } label: {
            label
        }
        .accessibilityLabel(Text("Add"))
    }
}

struct NewDocumentButtons: View {
    let vehicle: Vehicle
    /// Also any other paper: only in the Documents list.
    var includesOthers = false

    @Environment(AppRouter.self) private var router

    var body: some View {
        button(.insurance)
        button(.inspection)
        if !vehicle.hasRegistration { button(.registration) }
        if includesOthers {
            Divider()
            button(.other)
        }
    }

    private func button(_ kind: DocumentKind) -> some View {
        Button { router.sheet = .document(vehicle, kind) } label: {
            Label {
                Text(kind.title)
            } icon: {
                Image(systemName: kind.systemImage)
            }
        }
    }
}

struct NewReminderButtons: View {
    let vehicle: Vehicle

    @Environment(AppRouter.self) private var router

    var body: some View {
        ForEach(ReminderKind.allCases, id: \.self) { kind in
            Button { router.sheet = .reminder(vehicle, kind) } label: {
                Label { Text(kind.title) } icon: { Image(systemName: kind.systemImage) }
            }
        }
    }
}

struct VehicleSwitcher: View {
    let vehicles: [Vehicle]
    let current: Vehicle
    @Binding var selectedVehicleID: String

    var body: some View {
        // Buttons rather than a Picker: a menu shows a Button's second Text as a subtitle.
        ForEach(vehicles) { vehicle in
            Button { selectedVehicleID = vehicle.id.uuidString } label: {
                if vehicle.id == current.id {
                    Label(vehicle.displayName, systemImage: "checkmark")
                } else {
                    Text(vehicle.displayName)
                }
                if let plate = vehicle.plate { Text(verbatim: plate) }
            }
        }
    }
}

/// The History and Documents tabs: the selected car's screen, with a car
/// button at the top left when there is more than one.
struct VehicleTab<Content: View>: View {
    let emptyDetail: LocalizedStringKey
    @ViewBuilder let content: (Vehicle) -> Content

    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage(PreferenceKey.selectedVehicleID) private var selectedVehicleID = ""
    @Environment(AppRouter.self) private var router

    var body: some View {
        NavigationStack {
            if let vehicle = vehicles.selected(selectedVehicleID) {
                content(vehicle)
                    .id(vehicle.id)
                    .toolbar {
                        if vehicles.count > 1 {
                            ToolbarItem(placement: .topBarLeading) {
                                Menu {
                                    VehicleSwitcher(vehicles: vehicles, current: vehicle, selectedVehicleID: $selectedVehicleID)
                                } label: {
                                    Label(vehicle.displayName, systemImage: "car")
                                }
                            }
                        }
                    }
            } else {
                EmptyState(title: "No vehicle yet", systemImage: "car", detail: emptyDetail) {
                    Button("Add Vehicle") { router.sheet = .vehicle(nil) }.emptyStateAction()
                }
            }
        }
        // Another car picked from the menu at the top left.
        .sensoryFeedback(.selection, trigger: selectedVehicleID)
    }
}
