import SwiftUI

struct AddMenu<MenuLabel: View>: View {
    let vehicle: Vehicle
    @ViewBuilder let label: MenuLabel

    @Environment(AppRouter.self) private var router

    /// In the owner's words, by what they want to do: write down what happened
    /// (something paid or done, the reading), add a policy, an inspection or
    /// the registration, or be reminded of something to do. A tax such as a
    /// road tax is a reminder of the tax kind; paying it is a record. An
    /// inspection is a document: its validity end is what comes up, so it is
    /// no reminder.
    var body: some View {
        Menu {
            Button("Expense", systemImage: "creditcard") { router.sheet = .expense(vehicle) }
            Button("Odometer", systemImage: "gauge.with.dots.needle.33percent") { router.sheet = .odometer(vehicle) }
            // What is added is the policy, the inspection, the registration;
            // its document is a file kept in that form.
            Section {
                NewDocumentButtons(vehicle: vehicle)
            }
            Section("Remind Me") {
                ForEach(ReminderKind.allCases, id: \.self) { kind in
                    Button { router.sheet = .reminder(vehicle, kind) } label: {
                        Label { Text(kind.title) } icon: { Image(systemName: kind.systemImage) }
                    }
                }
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

    /// A new paper of this kind.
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
