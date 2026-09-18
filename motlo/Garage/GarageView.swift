//
//  GarageView.swift
//  motlo
//
//  The selected vehicle's page: its plate, what's due and its numbers. The
//  navigation title is the vehicle switcher.
//

import MotloData
import MotloDomain
import QuickLook
import SwiftData
import SwiftUI

/// How far the header has scrolled past the top, so the navigation bar can match it.
private struct HeaderOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

struct GarageView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage("selectedVehicleID") private var selectedVehicleID = ""
    @State private var sheet: GarageSheet?

    var body: some View {
        NavigationStack {
            Group {
                if let vehicle = vehicles.selected(selectedVehicleID) {
                    VehicleDashboard(vehicle: vehicle, vehicles: vehicles, selectedVehicleID: $selectedVehicleID, sheet: $sheet)
                        .id(vehicle.id)
                        .transition(.opacity)
                } else {
                    EmptyGarage { sheet = .newVehicle }
                        .transition(.opacity)
                }
            }
            .animation(.default, value: selectedVehicleID)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Settings", systemImage: "gearshape") { sheet = .settings }
                }
            }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .settings: SettingsView()
            case .paywall: PaywallView()
            case .newVehicle: VehicleForm(vehicle: nil) { selectedVehicleID = $0.id.uuidString }
            case let .editVehicle(vehicle): VehicleForm(vehicle: vehicle)
            case let .odometer(vehicle): OdometerForm(vehicle: vehicle)
            case let .record(kind, vehicle, coverage, item): RecordForm(vehicle: vehicle, kind: kind, coverage: coverage, item: item)
            }
        }
    }
}

enum GarageSheet: Identifiable {
    case settings
    case paywall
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
        case .settings: "settings"
        case .paywall: "paywall"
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
    @Environment(PremiumStore.self) private var premium
    @AppStorage("selectedTab") private var tab = RootTab.garage
    @State private var preview: URL?
    /// Fades the dashboard in once, instead of it snapping into place.
    @State private var appeared = false
    /// The navigation bar stays clear over the header and only turns solid once it scrolls away.
    @State private var scrolledPastHeader = false

    var body: some View {
        let items = vehicle.dueItems()
        let next = items.first { $0.status != .overdue }
        let overdue = items.filter { $0.status == .overdue }
        let later = items.filter { $0.status != .overdue && $0.id != next?.id }
        let unit = vehicle.distanceUnit

        ScrollView {
            VStack(spacing: -32) {
                GarageHeader(vehicle: vehicle) {
                    sheet = .odometer(vehicle)
                } showSpending: {
                    tab = .expenses
                }
                VStack(spacing: 12) {
                    if let other = vehicleWithOverdue {
                        overdueElsewhere(other)
                    }
                    if let next {
                        let document = vehicle.document(for: next)
                        NextUpCard(item: next, unit: unit, documentTitle: document.map { String(localized: $0.kind.title) }) {
                            sheet = .record(for: next, of: vehicle)
                        } openDocument: {
                            preview = document?.previewURL()
                        }
                    }
                    if !overdue.isEmpty {
                        rows(overdue, unit: unit)
                            .background(Color.statusOverdue.opacity(0.1), in: .rect(cornerRadius: 22, style: .continuous))
                    }
                    if !later.isEmpty {
                        rows(later, unit: unit).card()
                    }
                    if items.isEmpty {
                        setUpReminders
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity)
                .background(Color(.systemGroupedBackground),
                            in: UnevenRoundedRectangle(topLeadingRadius: 32, topTrailingRadius: 32, style: .continuous))
                .animation(.snappy, value: next?.id)
                .animation(.snappy, value: overdue.map(\.id))
                .animation(.snappy, value: later.map(\.id))
            }
            .background {
                GeometryReader { proxy in
                    Color.clear.preference(key: HeaderOffsetKey.self, value: proxy.frame(in: .named("garageScroll")).minY)
                }
            }
        }
        .coordinateSpace(name: "garageScroll")
        .onPreferenceChange(HeaderOffsetKey.self) { minY in
            // The gradient stays flat brand blue for its first 30%; switching within
            // that band means the bar turns solid before the color underneath changes.
            let pastHeader = minY < -80
            if pastHeader != scrolledPastHeader {
                withAnimation(.easeInOut(duration: 0.2)) { scrolledPastHeader = pastHeader }
            }
        }
        // Blue above the header when pulled down, grey below the content.
        .background {
            VStack(spacing: 0) {
                Color.brand.frame(height: 320)
                Color(.systemGroupedBackground)
            }
            .ignoresSafeArea()
        }
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 12)
        .onAppear {
            withAnimation(.easeOut(duration: 0.35)) { appeared = true }
        }
        .navigationTitle(vehicle.displayName)
        .navigationBarTitleDisplayMode(.inline)
        // Transparent over the header's own blue; only turns into a solid bar once that scrolls away.
        .toolbarBackground(Color.brand, for: .navigationBar)
        .toolbarBackground(scrolledPastHeader ? .visible : .hidden, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarTitleMenu { vehicleMenu }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { addMenu }
        }
        .quickLookPreview($preview)
    }

    private func rows(_ items: [DueItem], unit: DistanceUnit) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if index > 0 {
                    Divider().padding(.leading, 66)
                }
                Button { sheet = .record(for: item, of: vehicle) } label: {
                    DueRow(item: item, unit: unit)
                }
                .buttonStyle(.pressable)
            }
        }
    }

    private var setUpReminders: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Set up reminders")
                .font(.headline)
                .padding(.horizontal, 4)
            VStack(spacing: 0) {
                ForEach([RecordKind.insurance, .inspection, .tax], id: \.self) { kind in
                    if kind != .insurance {
                        Divider().padding(.leading, 66)
                    }
                    Button { sheet = .record(kind, vehicle) } label: {
                        HStack(spacing: 12) {
                            Image(systemName: kind.systemImage)
                                .font(.body.weight(.semibold))
                                .foregroundStyle(.tint)
                                .frame(width: 40, height: 40)
                                .background(Color.accentColor.opacity(0.13), in: .rect(cornerRadius: 12, style: .continuous))
                            Text(kind.title).font(.body.weight(.semibold))
                            Spacer()
                            Image(systemName: "plus.circle.fill").font(.title3).foregroundStyle(.tint)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.pressable)
                }
            }
            .card()
            Text("motlo reminds you before each date.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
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
            .padding(14)
            .card()
        }
        .buttonStyle(.pressable)
    }

    @ViewBuilder
    private var vehicleMenu: some View {
        VehicleSwitcher(vehicles: vehicles, current: vehicle, selectedVehicleID: $selectedVehicleID)
        Divider()
        Button("Edit Vehicle", systemImage: "pencil") { sheet = .editVehicle(vehicle) }
        // The free plan has one vehicle.
        Button("Add Vehicle", systemImage: "plus") { sheet = premium.isPro ? .newVehicle : .paywall }
    }
}

private extension Vehicle {
    /// The newest document on the record behind a due item: the policy, the report, the invoice.
    func document(for item: DueItem) -> VehicleDocument? {
        let behind = (records ?? []).filter { record in
            switch item.subject {
            case let .obligation(kind, coverage): record.kind == kind && (kind != .insurance || record.coverage == coverage)
            case let .maintenance(maintenance): record.maintenanceItems.contains(maintenance)
            }
        }
        return behind.sorted { $0.date > $1.date }
            .lazy
            .compactMap { $0.documents?.max { $0.createdAt < $1.createdAt } }
            .first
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
