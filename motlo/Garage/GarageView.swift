//
//  GarageView.swift
//  motlo
//
//  Home: the selected vehicle on motlo's blue, what is coming up and what was
//  last logged. The blue runs from the top edge down; as it scrolls away the
//  bar keeps the vehicle's name, so you always know which car you are looking at.
//

import MotloData
import MotloDomain
import SwiftData
import SwiftUI

struct GarageView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage("selectedVehicleID") private var selectedVehicleID = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sheet: GarageSheet?
    /// What the add sheet picked, opened once the add sheet has gone.
    @State private var nextSheet: GarageSheet?

    var body: some View {
        NavigationStack {
            Group {
                if let vehicle = vehicles.selected(selectedVehicleID) {
                    VehicleHome(vehicle: vehicle, vehicles: vehicles,
                                selectedVehicleID: $selectedVehicleID, sheet: $sheet)
                        .id(vehicle.id)
                        .transition(.opacity)
                } else {
                    EmptyGarage(sheet: $sheet)
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: selectedVehicleID)
        }
        .sheet(item: $sheet, onDismiss: showNextSheet) { sheet in
            switch sheet {
            case let .add(vehicle):
                AddSheet(vehicle: vehicle) { action in
                    nextSheet = Self.sheet(for: action, on: vehicle)
                    self.sheet = nil
                }
            case let .vehicle(vehicle):
                VehicleEditor(vehicle: vehicle) { selectedVehicleID = $0.id.uuidString }
            case let .mileage(vehicle): MileageEditor(vehicle: vehicle)
            case let .record(kind, vehicle): RecordEditor(vehicle: vehicle, kind: kind)
            case let .renewal(obligation): RenewalEditor(obligation: obligation)
            case let .newTracking(vehicle): NewTrackingView(vehicle: vehicle)
            case let .editObligation(obligation): ObligationEditor(obligation: obligation)
            case let .setup(vehicle): NavigationStack { TrackingSetupView(vehicle: vehicle) }
            case .paywall: PaywallView()
            }
        }
    }
}

extension GarageView {
    private func showNextSheet() {
        guard let next = nextSheet else { return }
        nextSheet = nil
        sheet = next
    }

    private static func sheet(for action: AddAction, on vehicle: Vehicle) -> GarageSheet {
        switch action {
        case let .renew(obligation): .renewal(obligation)
        case let .editObligation(obligation): .editObligation(obligation)
        case let .record(kind): .record(kind, vehicle)
        case .mileage: .mileage(vehicle)
        case .track: .newTracking(vehicle)
        }
    }
}

/// Where the Garage's own sheets come from. The editors themselves are shared
/// with the other tabs.
enum GarageSheet: Identifiable {
    case add(Vehicle)
    case vehicle(Vehicle?)
    case mileage(Vehicle)
    case record(RecordKind, Vehicle)
    case renewal(Obligation)
    case newTracking(Vehicle)
    case editObligation(Obligation)
    case setup(Vehicle)
    case paywall

    var id: String {
        switch self {
        case let .add(vehicle): "add-\(vehicle.id)"
        case let .vehicle(vehicle): "vehicle-\(vehicle?.id.uuidString ?? "new")"
        case let .mileage(vehicle): "mileage-\(vehicle.id)"
        case let .record(kind, vehicle): "record-\(kind.rawValue)-\(vehicle.id)"
        case let .renewal(obligation): "renewal-\(obligation.id)"
        case let .newTracking(vehicle): "track-\(vehicle.id)"
        case let .editObligation(obligation): "obligation-\(obligation.id)"
        case let .setup(vehicle): "setup-\(vehicle.id)"
        case .paywall: "paywall"
        }
    }
}

/// Pushed from the Garage.
private enum GarageRoute: Hashable {
    case mileage
}

private struct VehicleHome: View {
    let vehicle: Vehicle
    let vehicles: [Vehicle]
    @Binding var selectedVehicleID: String
    @Binding var sheet: GarageSheet?

    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(PremiumStore.self) private var premium
    @AppStorage("selectedTab") private var tab = RootTab.garage
    /// True once the vehicle's name has tucked under the bar, which then takes
    /// the name over so you always know which car you are looking at.
    @State private var barShowsName = false
    @Distance private var unit

    private static let scrollSpace = "garage"

    var body: some View {
        let due = vehicle.dueItems()
        let recent = Array(vehicle.sortedRecords.prefix(5))

        ScrollView {
            VStack(spacing: 0) {
                hero
                VStack(spacing: 22) {
                    upcomingSection(due)
                    recentSection(recent)
                }
                .padding(.top, 22)
                // Room to scroll the last card clear of the add button.
                .padding(.bottom, 92)
            }
        }
        .coordinateSpace(name: Self.scrollSpace)
        .background(Color.canvas)
        .safeAreaInset(edge: .top, spacing: 0) { bar }
        .overlay(alignment: .bottomTrailing) { addButton }
        .animation(reduceMotion ? nil : .default, value: due.map(\.id))
        .animation(reduceMotion ? nil : .default, value: recent.map(\.id))
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: GarageRoute.self) { route in
            switch route {
            case .mileage: MileageHistoryView(vehicle: vehicle)
            }
        }
        .navigationDestination(for: VehicleRecord.self) { RecordDetailView(record: $0) }
        .navigationDestination(for: Obligation.self) { ObligationDetailView(obligation: $0) }
    }

    // MARK: - The bar

    /// Empty until the hero's name scrolls behind it, and blue throughout: this
    /// is what carries motlo's colour up through the status bar, so it stays in
    /// the layout even with nothing in it. Its height is fixed, because a bar
    /// that grew when the name arrived would move the very content that decided
    /// the name belongs here.
    private var bar: some View {
        ZStack {
            if barShowsName {
                HStack(spacing: 12) {
                    Text(vehicle.displayName)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 8)
                    // Same sides as the hero, so the two read as one thing tucking up.
                    PlateView(text: vehicle.plate, height: 26)
                }
                .frame(maxWidth: .infinity)
                // Name and plate arrive together, from the right: a car pulling in.
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, minHeight: 40)
        .clipped()
        .background(Color.brand.ignoresSafeArea(edges: .top))
    }

    // MARK: - The hero

    /// The vehicle itself: what it is on the left, its plate centred against it
    /// on the right, and under them how far it has gone.
    private var hero: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 14) {
                Menu {
                    VehicleSwitcher(vehicles: vehicles, current: vehicle, selectedVehicleID: $selectedVehicleID)
                    Divider()
                    Button("Edit Vehicle", systemImage: "pencil") { sheet = .vehicle(vehicle) }
                    Button("Add Vehicle", systemImage: "plus") { addVehicle() }
                } label: {
                    identity
                }
                .accessibilityLabel(Text("Vehicle, \(vehicle.displayName)"))
                .accessibilityHint(Text("Switches vehicles"))
                // Measured on the name itself, so the bar picks it up the moment
                // it tucks under rather than waiting for the whole hero to leave.
                .background {
                    GeometryReader { proxy in
                        Color.clear.preference(key: NameHiddenKey.self,
                                               value: proxy.frame(in: .named(Self.scrollSpace)).maxY < 8)
                    }
                }

                Spacer(minLength: 8)
                PlateView(text: vehicle.plate, height: 38)
            }

            HStack(spacing: 10) {
                NavigationLink(value: GarageRoute.mileage) {
                    Dial(symbol: "gauge.with.dots.needle.33percent", title: "Mileage",
                         value: vehicle.latestMileage.map(unit.format) ?? String(localized: "Not set"),
                         caption: mileageCaption)
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 20)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            // One flat colour, bar and hero alike: nothing to fall out of step
            // while scrolling. Pulled down past the top it grows with the pull
            // rather than showing the canvas behind it.
            GeometryReader { proxy in
                let pulled = max(0, proxy.frame(in: .named(Self.scrollSpace)).minY)
                Color.brand
                    .frame(height: proxy.size.height + pulled)
                    .offset(y: -pulled)
            }
        }
        .onPreferenceChange(NameHiddenKey.self) { hidden in
            guard hidden != barShowsName else { return }
            guard !reduceMotion else { return barShowsName = hidden }
            withAnimation(.snappy(duration: 0.24)) { barShowsName = hidden }
        }
    }

    /// What the car is: its name, and under it the make, model and year.
    private var identity: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(vehicle.displayName)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.7))
            }
            HStack(spacing: 8) {
                if !vehicle.subtitle.isEmpty {
                    Text(vehicle.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.8))
                        .lineLimit(1)
                }
            }
        }
        .contentShape(.rect)
    }

    private var mileageCaption: String {
        guard let latest = vehicle.odometerHistory.latest else { return String(localized: "Tap to enter") }
        return latest.date.short
    }

    // MARK: - Upcoming

    /// Every tracked obligation: the dated ones nearest first, then those still
    /// waiting for a date.
    @ViewBuilder
    private func upcomingSection(_ due: [DueItem]) -> some View {
        let tracked = vehicle.trackedObligations
        let undated = tracked.filter { $0.dueDate == nil }
        CardSection(title: "Upcoming") {
            if tracked.isEmpty {
                EmptyRow(title: "Nothing tracked yet",
                         detail: "motlo reminds you 30, 7 and 1 days before a date, and on the day itself.",
                         action: "What should we track?") { sheet = .setup(vehicle) }
            } else {
                Rows(due) { item in
                    if let obligation = tracked.first(where: { $0.id == item.obligationID }) {
                        NavigationLink(value: obligation) {
                            DueRow(name: obligation.name, item: item)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                }
                if !due.isEmpty && !undated.isEmpty { Divider().padding(.leading, 16) }
                Rows(undated) { obligation in
                    Button { sheet = .editObligation(obligation) } label: {
                        UndatedRow(name: obligation.name)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Recent

    @ViewBuilder
    private func recentSection(_ records: [VehicleRecord]) -> some View {
        CardSection(title: "Recent") {
            if records.isEmpty {
                EmptyRow(title: "Nothing logged yet",
                         detail: "Services, repairs and expenses you log appear here, newest first.",
                         action: "Log Service") { sheet = .record(.maintenance, vehicle) }
            } else {
                Rows(records) { record in
                    NavigationLink(value: record) {
                        RecordRow(record: record)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 11)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("Delete", systemImage: "trash", role: .destructive) { context.delete(record) }
                    }
                }
                Divider().padding(.leading, 16)
                Button { tab = .history } label: {
                    MoreLabel(title: "See All")
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var addButton: some View {
        Button { sheet = .add(vehicle) } label: {
            AddButtonLabel()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Add"))
        .padding(.trailing, 20)
        .padding(.bottom, 12)
    }

    /// The free plan keeps one vehicle; a second one is what Pro is for.
    private func addVehicle() {
        sheet = premium.isPro ? .vehicle(nil) : .paywall
    }
}

// MARK: - Pieces
