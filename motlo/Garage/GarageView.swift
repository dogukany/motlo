//
//  GarageView.swift
//  motlo
//
//  Home: the selected vehicle on motlo's blue, what it has cost this year,
//  what is coming up and what was last logged. The blue runs from the top edge
//  down; as it scrolls away the bar keeps the vehicle's name, so you always
//  know which car you are looking at.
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
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case let .vehicle(vehicle):
                VehicleEditor(vehicle: vehicle) { selectedVehicleID = $0.id.uuidString }
            case let .mileage(vehicle): MileageEditor(vehicle: vehicle)
            case let .record(kind, vehicle): RecordEditor(vehicle: vehicle, kind: kind)
            case let .reminder(reminder, vehicle): ReminderEditor(vehicle: vehicle, reminder: reminder)
            case .paywall: PaywallView()
            }
        }
    }
}

/// Where the Garage's own sheets come from. The editors themselves are shared
/// with the other tabs.
enum GarageSheet: Identifiable {
    case vehicle(Vehicle?)
    case mileage(Vehicle)
    case record(RecordKind, Vehicle)
    case reminder(VehicleReminder?, Vehicle)
    case paywall

    var id: String {
        switch self {
        case let .vehicle(vehicle): "vehicle-\(vehicle?.id.uuidString ?? "new")"
        case let .mileage(vehicle): "mileage-\(vehicle.id)"
        case let .record(kind, vehicle): "record-\(kind.rawValue)-\(vehicle.id)"
        case let .reminder(reminder, vehicle): "reminder-\(reminder?.id.uuidString ?? "new")-\(vehicle.id)"
        case .paywall: "paywall"
        }
    }
}

/// Pushed from the Garage.
private enum GarageRoute: Hashable {
    case mileage, reminders, spending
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
    @State private var completed: UUID?
    @State private var racing = false
    @Distance private var unit

    private static let scrollSpace = "garage"

    var body: some View {
        let due = vehicle.upcoming()
        let recent = Array(vehicle.sortedRecords.prefix(5))

        ScrollView {
            VStack(spacing: 0) {
                hero
                VStack(spacing: 22) {
                    remindersSection(due)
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
            case .reminders: RemindersView(vehicle: vehicle)
            case .spending: SpendingView(vehicle: vehicle)
            }
        }
        .navigationDestination(for: VehicleRecord.self) { RecordDetailView(record: $0) }
        .sensoryFeedback(.success, trigger: completed)
        .fullScreenCover(isPresented: $racing) { RaceGame() }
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
    /// on the right, and under them the two figures that matter — how far it
    /// has gone and what it has cost.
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
                // Outside the menu, so the long press is ours alone: hold the
                // plate and the car goes for a drive.
                PlateView(text: vehicle.plate, height: 38)
                    .onLongPressGesture(minimumDuration: 1.1) { racing = true }
            }

            HStack(spacing: 10) {
                NavigationLink(value: GarageRoute.mileage) {
                    Dial(symbol: "gauge.with.dots.needle.33percent", title: "Mileage",
                         value: vehicle.latestMileage.map(unit.format) ?? String(localized: "Not set"),
                         caption: mileageCaption)
                }
                .buttonStyle(.plain)

                NavigationLink(value: GarageRoute.spending) {
                    Dial(symbol: "chart.bar", title: "This year",
                         value: spentThisYear, caption: monthlyAverage)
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

    /// What the car is: its name, and under it the year and what it runs on.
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
                if let fuel = vehicle.fuel {
                    Chip(symbol: fuel.isElectric ? "bolt.fill" : "fuelpump.fill", title: fuel.title)
                }
            }
        }
        .contentShape(.rect)
    }

    private var mileageCaption: String {
        guard let latest = vehicle.odometerHistory.latest else { return String(localized: "Tap to enter") }
        return latest.date.short
    }

    private var spentThisYear: String {
        Money.format(vehicle.spending(from: yearStart), currency: vehicle.currencyCode)
    }

    private var monthlyAverage: String {
        let months = Calendar.current.component(.month, from: .now)
        let average = vehicle.spending(from: yearStart) / max(1, months)
        return String(localized: "\(Money.format(average, currency: vehicle.currencyCode)) a month")
    }

    private var yearStart: Date {
        Calendar.current.dateInterval(of: .year, for: .now)?.start ?? .now
    }

    // MARK: - Upcoming

    @ViewBuilder
    private func remindersSection(_ due: [Upcoming]) -> some View {
        CardSection(title: "Upcoming") {
            if due.isEmpty {
                EmptyRow(title: "Nothing coming up",
                         detail: "motlo reminds you 30, 7 and 1 days before a date, and warns you as a mileage comes close.",
                         action: "Add Reminder") { sheet = .reminder(nil, vehicle) }
            } else {
                Rows(Array(due.prefix(4)), row: reminderRow)
                if due.count > 4 {
                    Divider().padding(.leading, 16)
                    NavigationLink(value: GarageRoute.reminders) { MoreLabel(title: "All Reminders") }
                        .buttonStyle(.plain)
                }
            }
        }
    }

    private func reminderRow(_ upcoming: Upcoming) -> some View {
        HStack(spacing: 8) {
            Button { sheet = .reminder(upcoming.reminder, vehicle) } label: {
                ReminderRow(due: upcoming.due, unit: unit)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)

            Button { complete(upcoming.reminder) } label: {
                Image(systemName: "checkmark.circle")
                    .font(.title3)
                    .foregroundStyle(.tint)
                    .padding(.vertical, 6)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Mark as Done"))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .contextMenu {
            Button(String(localized: upcoming.reminder.kind.recordKind.addTitle),
                   systemImage: upcoming.reminder.kind.symbol) {
                sheet = .record(upcoming.reminder.kind.recordKind, vehicle)
            }
            Button("Mark as Done", systemImage: "checkmark") { complete(upcoming.reminder) }
            Button("Delete", systemImage: "trash", role: .destructive) {
                context.delete(upcoming.reminder)
            }
        }
    }

    private func complete(_ reminder: VehicleReminder) {
        reminder.complete(mileage: vehicle.latestMileage)
        completed = reminder.id
    }

    // MARK: - Recent

    @ViewBuilder
    private func recentSection(_ records: [VehicleRecord]) -> some View {
        CardSection(title: "Recent") {
            if records.isEmpty {
                EmptyRow(title: "Nothing logged yet",
                         detail: "Services, fuel and expenses you log appear here, newest first.",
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
        Menu {
            Section {
                ForEach([RecordKind.maintenance, .fuel, .expense, .repair], id: \.self) { kind in
                    Button(String(localized: kind.addTitle), systemImage: kind.symbol) {
                        sheet = .record(kind, vehicle)
                    }
                }
            }
            Section {
                ForEach([RecordKind.insurance, .inspection, .tax], id: \.self) { kind in
                    Button(String(localized: kind.addTitle), systemImage: kind.symbol) {
                        sheet = .record(kind, vehicle)
                    }
                }
            }
            Section {
                Button("Add Reminder", systemImage: "bell.badge") { sheet = .reminder(nil, vehicle) }
                Button("Update Mileage", systemImage: "gauge.with.dots.needle.33percent") { sheet = .mileage(vehicle) }
            }
        } label: {
            AddButtonLabel()
                .accessibilityLabel(Text("Add"))
        }
        .padding(.trailing, 20)
        .padding(.bottom, 12)
    }

    /// The free plan keeps one vehicle; a second one is what Pro is for.
    private func addVehicle() {
        sheet = premium.isPro ? .vehicle(nil) : .paywall
    }
}

// MARK: - Pieces
