import MotloKit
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

/// The History and Documents tabs: the car picked in the Garage, under the
/// tab's own title alone (2026-10-30: a car button or the car's name there
/// only repeated the Garage).
struct VehicleTab<Content: View>: View {
    let emptyDetail: LocalizedStringKey
    @ViewBuilder let content: (Vehicle) -> Content

    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage(PreferenceKey.selectedVehicleID) private var selectedVehicleID = ""
    @Environment(AppRouter.self) private var router

    var body: some View {
        let vehicle = vehicles.selected(selectedVehicleID)
        NavigationStack {
            if let vehicle {
                content(vehicle)
            } else {
                EmptyState(title: "No vehicle yet", systemImage: "car", detail: emptyDetail) {
                    Button("Add Vehicle") { router.sheet = .vehicle(nil) }.emptyStateAction()
                }
            }
        }
        // On the stack: screens pushed for a car picked away or deleted close with it.
        .id(vehicle?.id)
    }
}
