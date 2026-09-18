//
//  GarageView.swift
//  motlo
//
//  The selected vehicle's page: its plate, what's due and its numbers. The
//  navigation title is the vehicle switcher.
//

import MotloData
import MotloDomain
import SwiftData
import SwiftUI

struct GarageView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage("selectedVehicleID") private var selectedVehicleID = ""
    @State private var sheet: GarageSheet?

    private var vehicle: Vehicle? {
        vehicles.first { $0.id.uuidString == selectedVehicleID } ?? vehicles.first
    }

    var body: some View {
        NavigationStack {
            if let vehicle {
                VehicleDashboard(vehicle: vehicle, vehicles: vehicles, selectedVehicleID: $selectedVehicleID, sheet: $sheet)
            } else {
                EmptyGarage { sheet = .newVehicle }
            }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .newVehicle: VehicleForm(vehicle: nil) { selectedVehicleID = $0.id.uuidString }
            case let .editVehicle(vehicle): VehicleForm(vehicle: vehicle)
            case let .odometer(vehicle): OdometerForm(vehicle: vehicle)
            case let .record(kind, vehicle, coverage, item): RecordForm(vehicle: vehicle, kind: kind, coverage: coverage, item: item)
            }
        }
    }
}

enum GarageSheet: Identifiable {
    case newVehicle
    case editVehicle(Vehicle)
    case odometer(Vehicle)
    case record(RecordKind, Vehicle, coverage: InsuranceCoverage? = nil, item: MaintenanceItem? = nil)

    /// A new record for what is due: renewing a policy, or doing a service item.
    static func record(for item: DueItem, of vehicle: Vehicle) -> GarageSheet {
        switch item.subject {
        case let .obligation(kind, coverage): .record(kind, vehicle, coverage: coverage)
        case let .maintenance(maintenance): .record(.maintenance, vehicle, item: maintenance)
        }
    }

    var id: String {
        switch self {
        case .newVehicle: "new"
        case let .editVehicle(vehicle): "edit-\(vehicle.id)"
        case let .odometer(vehicle): "odometer-\(vehicle.id)"
        case let .record(kind, vehicle, _, _): "record-\(kind)-\(vehicle.id)"
        }
    }
}

private struct VehicleDashboard: View {
    let vehicle: Vehicle
    let vehicles: [Vehicle]
    @Binding var selectedVehicleID: String
    @Binding var sheet: GarageSheet?

    var body: some View {
        let items = vehicle.dueItems()
        List {
            Section {
                header(items)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())

            if let other = vehicleWithOverdue {
                Section { overdueElsewhere(other) }
            }

            Section {
                HStack(spacing: 12) {
                    Button { sheet = .odometer(vehicle) } label: { mileageTile }
                        .buttonStyle(.plain)
                    spendingTile
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())

            ForEach([DueStatus.overdue, .soon, .ok], id: \.self) { status in
                let rows = items.filter { $0.status == status }
                if !rows.isEmpty {
                    Section(status.sectionTitle) {
                        ForEach(rows) { item in
                            Button { sheet = .record(for: item, of: vehicle) } label: {
                                DueRow(item: item, vehicle: vehicle)
                            }
                            .foregroundStyle(.primary)
                        }
                    }
                }
            }

            if items.isEmpty {
                Section {
                    ForEach([RecordKind.insurance, .inspection, .tax], id: \.self) { kind in
                        Button { sheet = .record(kind, vehicle) } label: {
                            Label { Text(kind.title) } icon: { Image(systemName: kind.systemImage) }
                        }
                    }
                } header: {
                    Text("Set up reminders")
                } footer: {
                    Text("motlo reminds you before each date.")
                }
            }
        }
        .listSectionSpacing(.compact)
        .contentMargins(.top, 4, for: .scrollContent)
        .navigationTitle(vehicle.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarTitleMenu { vehicleMenu }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { addMenu }
        }
    }

    private var addMenu: some View {
        Menu {
            Section {
                ForEach([RecordKind.maintenance, .repair, .expense], id: \.self, content: addButton)
            }
            Section {
                ForEach([RecordKind.insurance, .inspection, .tax], id: \.self, content: addButton)
            }
            Button("Mileage", systemImage: "gauge.with.dots.needle.33percent") { sheet = .odometer(vehicle) }
        } label: {
            Label("Add", systemImage: "plus")
        }
    }

    private func addButton(_ kind: RecordKind) -> some View {
        Button { sheet = .record(kind, vehicle) } label: {
            Label { Text(kind.title) } icon: { Image(systemName: kind.systemImage) }
        }
    }

    // MARK: - Header

    /// Plate, model line and a one-sentence status, centred like a profile.
    private func header(_ items: [DueItem]) -> some View {
        VStack(spacing: 8) {
            PlateView(text: vehicle.plate, bandCode: vehicle.country.plateBandCode, height: 50)
                .padding(.bottom, 4)
            if !details.isEmpty {
                Text(details)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Headline(items: items)
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
                .padding(.top, 8)
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 4)
    }

    /// Model, year and fuel; the model is left out when it is already the title.
    private var details: String {
        let makeAndModel = [vehicle.make, vehicle.model].compactMap { $0 }.joined(separator: " ")
        let parts = [
            vehicle.nickname == nil ? nil : makeAndModel,
            vehicle.modelYear.map { String($0) },
            vehicle.fuel.map { String(localized: $0.title) },
        ]
        return parts.compactMap { $0 }.joined(separator: " · ")
    }

    // MARK: - Numbers

    private var mileageTile: some View {
        StatTile(title: "Mileage", systemImage: "gauge.with.dots.needle.33percent") {
            Text(vehicle.lastOdometer.map { vehicle.distanceUnit.format($0.value) } ?? "—")
        } caption: {
            if let odometer = vehicle.lastOdometer {
                Text("Updated \(Text(odometer.date, format: .relative(presentation: .named)))")
            } else {
                Text("Tap to enter")
            }
        } accessory: {
            Image(systemName: "plus.circle.fill")
                .font(.title3)
                .foregroundStyle(.tint)
        }
    }

    private var spendingTile: some View {
        StatTile(title: "Expenses", systemImage: "creditcard") {
            Text(Money.format(minor: spentThisYear, currency: vehicle.country.currencyCode, wholeUnits: true))
        } caption: {
            Text("This year")
        } accessory: {
            EmptyView()
        }
    }

    private var spentThisYear: Int {
        let start = Calendar.current.dateInterval(of: .year, for: .now)?.start ?? .now
        return vehicle.spending(since: start)[vehicle.country.currencyCode] ?? 0
    }

    // MARK: - Other vehicles

    private var vehicleWithOverdue: (vehicle: Vehicle, item: DueItem)? {
        for other in vehicles where other.id != vehicle.id {
            if let item = other.dueItems().first(where: { $0.status == .overdue }) { return (other, item) }
        }
        return nil
    }

    /// Something overdue on another vehicle stays visible from this one.
    private func overdueElsewhere(_ other: (vehicle: Vehicle, item: DueItem)) -> some View {
        Button { selectedVehicleID = other.vehicle.id.uuidString } label: {
            HStack(spacing: 12) {
                Image(systemName: "exclamationmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.statusOverdue)
                VStack(alignment: .leading, spacing: 2) {
                    Text(other.vehicle.displayName)
                        .font(.subheadline.weight(.semibold))
                    Text(verbatim: "\(String(localized: other.item.subject.title)) · \(other.item.value(in: other.vehicle.distanceUnit))")
                        .font(.caption)
                        .foregroundStyle(.statusOverdue)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .foregroundStyle(.primary)
    }

    @ViewBuilder
    private var vehicleMenu: some View {
        // Buttons rather than a Picker: menus show a Button's second Text as a subtitle.
        ForEach(vehicles) { other in
            Button { selectedVehicleID = other.id.uuidString } label: {
                if other.id == vehicle.id {
                    Label(other.displayName, systemImage: "checkmark")
                } else {
                    Text(other.displayName)
                }
                Text(summary(of: other))
            }
        }
        Divider()
        Button("Edit Vehicle", systemImage: "pencil") { sheet = .editVehicle(vehicle) }
        Button("Add Vehicle", systemImage: "plus") { sheet = .newVehicle }
    }

    private func summary(of vehicle: Vehicle) -> String {
        guard let next = vehicle.dueItems().first else { return vehicle.plate }
        return "\(vehicle.plate) · \(String(localized: next.subject.title)) · \(next.value(in: vehicle.distanceUnit))"
    }
}

/// A number with its label, on a card.
private struct StatTile<Value: View, Caption: View, Accessory: View>: View {
    let title: LocalizedStringKey
    let systemImage: String
    @ViewBuilder let value: Value
    @ViewBuilder let caption: Caption
    @ViewBuilder let accessory: Accessory

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(title, systemImage: systemImage)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                accessory
            }
            .frame(minHeight: 28)
            value
                .font(.title2.weight(.bold))
                .fontDesign(.rounded)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            caption
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 22, style: .continuous))
        .contentShape(.rect)
    }
}

/// "2 things due soon." The counts carry the status colour.
private struct Headline: View {
    let items: [DueItem]

    var body: some View {
        let overdue = items.filter { $0.status == .overdue }.count
        let soon = items.filter { $0.status == .soon }.count
        let overdueText = Text("\(overdue) things").foregroundStyle(.statusOverdue)
        let soonText = Text("\(soon) things").foregroundStyle(.statusSoon)
        switch (overdue, soon) {
        case (0, 0) where items.isEmpty: Text("Nothing tracked yet.")
        case (0, 0): Text("All good.")
        case (_, 0): Text("\(overdueText) overdue.")
        case (0, _): Text("\(soonText) due soon.")
        default: Text("\(overdueText) overdue, \(soonText) due soon.")
        }
    }
}

private extension DueStatus {
    var sectionTitle: LocalizedStringKey {
        switch self {
        case .overdue: "Overdue"
        case .soon: "Due soon"
        case .ok: "Later"
        }
    }
}

private struct EmptyGarage: View {
    let addVehicle: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Image(.mascot)
                .resizable()
                .scaledToFit()
                .frame(width: 200)
                .accessibilityHidden(true)
            Text("Your garage is empty")
                .font(.title.weight(.bold))
                .padding(.top, 28)
            Text("Add your car and motlo will remind you of inspection, insurance and tax dates.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.top, 8)
            Button(action: addVehicle) {
                Text("Add Vehicle").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .padding(.top, 28)
        }
        .padding(.horizontal, 32)
    }
}
