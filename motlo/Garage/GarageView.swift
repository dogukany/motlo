//
//  GarageView.swift
//  motlo
//
//  The selected vehicle's page: its plate and numbers, what's coming up, and
//  its most recent records. The navigation title is the vehicle switcher.
//

import MotloData
import MotloDomain
import QuickLook
import SwiftData
import SwiftUI

struct GarageView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage("selectedVehicleID") private var selectedVehicleID = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sheet: GarageSheet?

    var body: some View {
        NavigationStack {
            Group {
                if let vehicle = vehicles.selected(selectedVehicleID) {
                    VehicleDashboard(vehicle: vehicle, vehicles: vehicles, selectedVehicleID: $selectedVehicleID, sheet: $sheet)
                        .id(vehicle.id)
                        .transition(.opacity)
                } else {
                    EmptyGarage(sheet: $sheet) { sheet = .newVehicle }
                        .transition(.opacity)
                }
            }
            .animation(reduceMotion ? nil : .default, value: selectedVehicleID)
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .settings: SettingsView()
            case .paywall: PaywallView()
            case .newVehicle: VehicleForm(vehicle: nil) { selectedVehicleID = $0.id.uuidString }
            case let .editVehicle(vehicle): VehicleForm(vehicle: vehicle)
            case let .odometer(vehicle): OdometerForm(vehicle: vehicle)
            case let .record(kind, vehicle, coverage): RecordForm(vehicle: vehicle, kind: kind, coverage: coverage)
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
    case record(RecordKind, Vehicle, coverage: InsuranceCoverage? = nil)

    /// A new record for what is due: renewing a policy.
    static func record(for item: DueItem, of vehicle: Vehicle) -> GarageSheet {
        switch item.subject {
        case let .obligation(kind, coverage): .record(kind, vehicle, coverage: coverage)
        }
    }

    var id: String {
        switch self {
        case .settings: "settings"
        case .paywall: "paywall"
        case .newVehicle: "new"
        case let .editVehicle(vehicle): "edit-\(vehicle.id)"
        case let .odometer(vehicle): "odometer-\(vehicle.id)"
        case let .record(kind, vehicle, _): "record-\(kind)-\(vehicle.id)"
        }
    }
}

private struct VehicleDashboard: View {
    let vehicle: Vehicle
    let vehicles: [Vehicle]
    @Binding var selectedVehicleID: String
    @Binding var sheet: GarageSheet?
    @Environment(PremiumStore.self) private var premium
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("selectedTab") private var tab = RootTab.garage
    @State private var preview: URL?
    @State private var editingRecord: VehicleRecord?
    /// Fades the dashboard in once, instead of it snapping into place.
    @State private var appeared = false

    var body: some View {
        let items = vehicle.dueItems()
        let featured = items.first
        let rest = Array(items.dropFirst())
        let unit = vehicle.distanceUnit
        let recent = Array((vehicle.records ?? []).sorted { $0.date > $1.date }.prefix(3))

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                GarageHeader(vehicle: vehicle) {
                    sheet = .odometer(vehicle)
                } showSpending: {
                    tab = .expenses
                }
                VStack(alignment: .leading, spacing: 22) {
                    if let other = vehicleWithOverdue {
                        overdueElsewhere(other)
                    }
                    if let featured {
                        VStack(alignment: .leading, spacing: 10) {
                            sectionTitle("Upcoming")
                            let document = vehicle.document(for: featured)
                            NextUpCard(item: featured, unit: unit, documentTitle: document.map { String(localized: $0.kind.title) }) {
                                sheet = .record(for: featured, of: vehicle)
                            } openDocument: {
                                preview = document?.previewURL()
                            }
                            if !rest.isEmpty {
                                rows(rest, unit: unit)
                            }
                        }
                    } else {
                        setUpReminders
                    }
                    recentActivity(recent)
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 88)
                .frame(maxWidth: .infinity, alignment: .leading)
                .animation(reduceMotion ? nil : .snappy, value: rest.map(\.id))
                .animation(reduceMotion ? nil : .snappy, value: recent.map(\.id))
            }
        }
        .coordinateSpace(name: GarageMetrics.scrollSpace)
        .background(Color(.systemGroupedBackground))
        .opacity(appeared ? 1 : 0)
        .offset(y: appeared ? 0 : 12)
        .onAppear {
            guard !reduceMotion else { return appeared = true }
            withAnimation(.easeOut(duration: 0.35)) { appeared = true }
        }
        .overlay(alignment: .bottomTrailing) {
            addMenu
                .padding(.trailing, 20)
                .padding(.bottom, 16)
                .scaleEffect(appeared ? 1 : 0.6)
                .opacity(appeared ? 1 : 0)
        }
        .navigationTitle(vehicle.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.brand, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbarTitleMenu { vehicleMenu }
        .quickLookPreview($preview)
        .sheet(item: $editingRecord) { RecordForm(record: $0) }
    }

    private func sectionTitle(_ key: LocalizedStringKey) -> some View {
        Text(key)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.secondary)
    }

    private func rows(_ items: [DueItem], unit: DistanceUnit) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if index > 0 {
                    Divider().padding(.leading, 35)
                }
                Button { sheet = .record(for: item, of: vehicle) } label: {
                    DueRow(item: item, unit: unit)
                }
                .buttonStyle(.plain)
            }
        }
        .floatingCard()
    }

    /// The last few records, newest first; a link into the full history.
    @ViewBuilder
    private func recentActivity(_ records: [VehicleRecord]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Recent activity")
            if records.isEmpty {
                recentActivityEmptyState
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(records.enumerated()), id: \.element.id) { index, record in
                        if index > 0 {
                            Divider().padding(.leading, 66)
                        }
                        Button { editingRecord = record } label: {
                            RecordRow(record: record, unit: vehicle.distanceUnit)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                withAnimation(reduceMotion ? nil : .snappy) { context.delete(record) }
                            }
                        }
                    }
                    Divider().padding(.leading, 16)
                    Button { tab = .history } label: {
                        HStack {
                            Text("See all")
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.tint)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
                .floatingCard()
            }
        }
    }

    private var recentActivityEmptyState: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Nothing recorded yet")
                .font(.body.weight(.semibold))
            Text("Services, renewals and expenses you add appear here.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Button("Add Record") { sheet = .record(.maintenance, vehicle) }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .padding(.top, 4)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .floatingCard()
    }

    private var setUpReminders: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Set up reminders")
            VStack(spacing: 0) {
                ForEach([RecordKind.insurance, .inspection, .tax], id: \.self) { kind in
                    if kind != .insurance {
                        Divider().padding(.leading, 48)
                    }
                    Button { sheet = .record(kind, vehicle) } label: {
                        HStack(spacing: 12) {
                            Image(systemName: kind.systemImage)
                                .font(.body)
                                .foregroundStyle(.tint)
                                .frame(width: 20)
                            Text(kind.title).font(.body.weight(.semibold))
                            Spacer()
                            Image(systemName: "plus")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
            .floatingCard()
            Text("motlo reminds you before each date.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    /// The floating button that adds a record, service or mileage reading.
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
            Image(systemName: "plus")
                .font(.title2.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 56, height: 56)
                .background(Color.accentColor, in: .circle)
                .shadow(color: .black.opacity(0.2), radius: 10, y: 4)
        }
        .accessibilityLabel(Text("Add"))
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
                Circle()
                    .fill(Color.statusOverdue)
                    .frame(width: 7, height: 7)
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
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .floatingCard()
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var vehicleMenu: some View {
        VehicleSwitcher(vehicles: vehicles, current: vehicle, selectedVehicleID: $selectedVehicleID)
        Divider()
        Button("Edit Vehicle", systemImage: "pencil") { sheet = .editVehicle(vehicle) }
        // The free plan has one vehicle.
        Button("Add Vehicle", systemImage: "plus") { sheet = premium.isPro ? .newVehicle : .paywall }
        Divider()
        Button("Settings", systemImage: "gearshape") { sheet = .settings }
    }
}

private extension Vehicle {
    /// The newest document on the record behind a due item: the policy or the report.
    func document(for item: DueItem) -> VehicleDocument? {
        guard case let .obligation(kind, coverage) = item.subject else { return nil }
        let behind = (records ?? []).filter { $0.kind == kind && (kind != .insurance || $0.coverage == coverage) }
        return behind.sorted { $0.date > $1.date }
            .lazy
            .compactMap { $0.documents?.max { $0.createdAt < $1.createdAt } }
            .first
    }
}

private struct EmptyGarage: View {
    @Binding var sheet: GarageSheet?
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
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Settings", systemImage: "gearshape") { sheet = .settings }
            }
        }
    }
}
