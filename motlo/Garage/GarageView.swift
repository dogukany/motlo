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
            case .settings: SettingsView()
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
    case settings
    case paywall

    var id: String {
        switch self {
        case let .vehicle(vehicle): "vehicle-\(vehicle?.id.uuidString ?? "new")"
        case let .mileage(vehicle): "mileage-\(vehicle.id)"
        case let .record(kind, vehicle): "record-\(kind.rawValue)-\(vehicle.id)"
        case let .reminder(reminder, vehicle): "reminder-\(reminder?.id.uuidString ?? "new")-\(vehicle.id)"
        case .settings: "settings"
        case .paywall: "paywall"
        }
    }
}

/// Pushed from the Garage.
private enum GarageRoute: Hashable {
    case mileage, reminders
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

    private var unit: DistanceUnit { vehicle.distanceUnit }
    private static let scrollSpace = "garage"

    var body: some View {
        let due = vehicle.dueReminders()
        let recent = Array(vehicle.sortedRecords.prefix(5))

        ScrollView {
            VStack(spacing: 0) {
                hero
                VStack(spacing: 22) {
                    remindersSection(due)
                    recentSection(recent)
                }
                .padding(.top, 22)
                .padding(.bottom, 24)
            }
        }
        .coordinateSpace(name: Self.scrollSpace)
        .background(Color.canvas)
        .safeAreaInset(edge: .top, spacing: 0) { bar }
        .animation(reduceMotion ? nil : .default, value: due.map(\.id))
        .animation(reduceMotion ? nil : .default, value: recent.map(\.id))
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: GarageRoute.self) { route in
            switch route {
            case .mileage: MileageHistoryView(vehicle: vehicle)
            case .reminders: RemindersView(vehicle: vehicle)
            }
        }
        .navigationDestination(for: VehicleRecord.self) { RecordDetailView(record: $0) }
        .sensoryFeedback(.success, trigger: completed)
    }

    // MARK: - The bar

    /// Always there, always blue: the two actions, and the vehicle's name once
    /// the hero has scrolled behind it.
    private var bar: some View {
        HStack(spacing: 12) {
            HeaderButton(title: "Settings", systemImage: "gearshape") { sheet = .settings }
            Spacer(minLength: 0)
            // One line, never two: the bar is a `safeAreaInset`, so growing it
            // would move the content that decided the name belongs here.
            if barShowsName {
                Text(vehicle.displayName)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .transition(.opacity.combined(with: .offset(y: 10)))
            }
            Spacer(minLength: 0)
            addMenu
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background(Color.brand.ignoresSafeArea(edges: .top))
    }

    // MARK: - The hero

    /// The vehicle itself: what it is on the left, its plate centred against it
    /// on the right, and under them the two figures that matter — how far it
    /// has gone and what it has cost.
    private var hero: some View {
        VStack(alignment: .leading, spacing: 0) {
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
            // Measured on the name itself, so the bar picks it up the moment it
            // tucks under rather than waiting for the whole hero to leave.
            .background {
                GeometryReader { proxy in
                    Color.clear.preference(key: NameHiddenKey.self,
                                           value: proxy.frame(in: .named(Self.scrollSpace)).maxY < 8)
                }
            }

            HStack(spacing: 10) {
                NavigationLink(value: GarageRoute.mileage) {
                    Dial(symbol: "gauge.with.dots.needle.33percent", title: "Mileage",
                         value: vehicle.latestMileage.map(unit.format) ?? String(localized: "Not set"),
                         caption: mileageCaption)
                }
                .buttonStyle(.plain)

                Button { tab = .expenses } label: {
                    Dial(symbol: "chart.bar", title: "This year",
                         value: spentThisYear, caption: monthlyAverage)
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 20)
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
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

    private var identity: some View {
        HStack(alignment: .center, spacing: 14) {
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
            Spacer(minLength: 8)
            PlateView(text: vehicle.plate, height: 38)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
    private func remindersSection(_ due: [DueEvaluation]) -> some View {
        CardSection(title: "Upcoming", surface: Color.surface) {
            if due.isEmpty {
                EmptyRow(title: "Nothing coming up",
                         detail: "motlo reminds you 30, 7 and 1 days before a date, and warns you as a mileage comes close.",
                         action: "Add Reminder") { sheet = .reminder(nil, vehicle) }
            } else {
                Rows(due.prefix(4).map(\.id)) { id in
                    if let evaluation = due.first(where: { $0.id == id }) {
                        reminderRow(evaluation)
                    }
                }
                if due.count > 4 {
                    Divider().padding(.leading, 16)
                    MoreRow(title: "All Reminders", value: GarageRoute.reminders)
                }
            }
        }
    }

    private func reminderRow(_ evaluation: DueEvaluation) -> some View {
        let reminder = vehicle.openReminders.first { $0.id == evaluation.id }
        return HStack(spacing: 8) {
            Button {
                if let reminder { sheet = .reminder(reminder, vehicle) }
            } label: {
                ReminderRow(due: evaluation, unit: unit)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)

            Button {
                reminder?.complete(mileage: vehicle.latestMileage)
                completed = reminder?.id
            } label: {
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
            if let reminder {
                Button(String(localized: reminder.kind.recordKind.addTitle),
                       systemImage: reminder.kind.symbol) { sheet = .record(reminder.kind.recordKind, vehicle) }
                Button("Mark as Done", systemImage: "checkmark") {
                    reminder.complete(mileage: vehicle.latestMileage)
                    completed = reminder.id
                }
                Button("Delete", systemImage: "trash", role: .destructive) { context.delete(reminder) }
            }
        }
    }

    // MARK: - Recent

    @ViewBuilder
    private func recentSection(_ records: [VehicleRecord]) -> some View {
        CardSection(title: "Recent", surface: Color.surface) {
            if records.isEmpty {
                EmptyRow(title: "Nothing logged yet",
                         detail: "Services, fuel and expenses you log appear here, newest first.",
                         action: "Log Service") { sheet = .record(.maintenance, vehicle) }
            } else {
                Rows(records.map(\.id)) { id in
                    if let record = records.first(where: { $0.id == id }) {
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
                }
                Divider().padding(.leading, 16)
                Button { tab = .history } label: {
                    MoreLabel(title: "See All")
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var addMenu: some View {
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
            HeaderButtonLabel(systemImage: "plus")
                .accessibilityLabel(Text("Add"))
        }
    }

    /// The free plan keeps one vehicle; a second one is what Pro is for.
    private func addVehicle() {
        sheet = premium.isPro ? .vehicle(nil) : .paywall
    }
}

// MARK: - Pieces

private struct NameHiddenKey: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

/// A titled group of rows, the way a grouped list draws one.
private struct CardSection<Content: View>: View {
    let title: LocalizedStringKey
    let surface: Color
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.horizontal, 20)

            VStack(spacing: 0) { content }
                .background(surface, in: .rect(cornerRadius: 16, style: .continuous))
                .padding(.horizontal, 16)
        }
    }
}

/// Rows with a hairline between them, like a list's.
private struct Rows<ID: Hashable, Row: View>: View {
    let ids: [ID]
    @ViewBuilder let row: (ID) -> Row

    init(_ ids: [ID], @ViewBuilder row: @escaping (ID) -> Row) {
        self.ids = ids
        self.row = row
    }

    var body: some View {
        ForEach(Array(ids.enumerated()), id: \.element) { index, id in
            if index > 0 {
                Divider().padding(.leading, 16)
            }
            row(id)
        }
    }
}

private struct EmptyRow: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    let action: LocalizedStringKey
    let perform: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.medium))
            Text(detail)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button(action, action: perform)
                .font(.subheadline.weight(.medium))
                .padding(.top, 4)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct MoreRow<Value: Hashable>: View {
    let title: LocalizedStringKey
    let value: Value

    var body: some View {
        NavigationLink(value: value) {
            MoreLabel(title: title)
        }
        .buttonStyle(.plain)
    }
}

private struct MoreLabel: View {
    let title: LocalizedStringKey

    var body: some View {
        HStack {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.tint)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(.rect)
    }
}

/// One of the bar's round actions, in white on the blue.
private struct HeaderButton: View {
    let title: LocalizedStringKey
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HeaderButtonLabel(systemImage: systemImage)
        }
        .accessibilityLabel(Text(title))
    }
}

private struct HeaderButtonLabel: View {
    let systemImage: String

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 34, height: 34)
            .background(.white.opacity(0.2), in: .circle)
    }
}

/// One of the hero's two dials: what it measures, where it stands, and the
/// line under it that says since when.
private struct Dial: View {
    let symbol: String
    let title: LocalizedStringKey
    let value: String
    let caption: String

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.caption2.weight(.semibold))
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .textCase(.uppercase)
                    .kerning(0.4)
            }
            .foregroundStyle(.white.opacity(0.8))
            Text(value)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
                .monospacedDigit()
                .contentTransition(.numericText())
                .minimumScaleFactor(0.6)
            Text(caption)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.7))
        }
        .lineLimit(1)
        .padding(.horizontal, 13)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.16), in: .rect(cornerRadius: 16, style: .continuous))
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// A small fact about the car, such as what it runs on.
private struct Chip: View {
    let symbol: String
    let title: LocalizedStringResource

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .semibold))
            Text(title)
                .font(.caption.weight(.medium))
        }
        .foregroundStyle(.white.opacity(0.9))
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(.white.opacity(0.16), in: .capsule)
    }
}

/// The vehicles, the current one checked, each with what is next on it.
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
                Text(summary(of: vehicle))
            }
        }
    }

    private func summary(of vehicle: Vehicle) -> String {
        guard let next = vehicle.dueReminders().first else { return vehicle.plate }
        return "\(vehicle.plate) · \(next.title) · \(next.value(unit: vehicle.distanceUnit))"
    }
}

private struct EmptyGarage: View {
    @Binding var sheet: GarageSheet?

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    Text("Your garage is empty")
                        .font(.title2.weight(.semibold))
                    Text("Add your car and motlo takes it from there.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.top, 6)

                    Button {
                        sheet = .vehicle(nil)
                    } label: {
                        Text("Add Vehicle").frame(maxWidth: 260)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .padding(.top, 24)

                    VStack(spacing: 0) {
                        Promise(symbol: "bell.badge", title: "Reminders",
                                detail: "Inspection, insurance and tax, well before the date.")
                        Divider().padding(.leading, 60)
                        Promise(symbol: "chart.bar", title: "What it costs",
                                detail: "Services, fuel and expenses, added up by year.")
                        Divider().padding(.leading, 60)
                        Promise(symbol: "doc.text", title: "Its papers",
                                detail: "Registration, policies and invoices, scanned and to hand.")
                    }
                    .background(Color.surface, in: .rect(cornerRadius: 16, style: .continuous))
                    .padding(.top, 36)
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity)
                // Centred while it fits, scrollable once it doesn't.
                .frame(minHeight: proxy.size.height, alignment: .center)
            }
        }
        .background(Color.canvas)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Settings", systemImage: "gearshape") { sheet = .settings }
            }
        }
    }
}

/// One line of what motlo does, on the empty garage.
private struct Promise: View {
    let symbol: String
    let title: LocalizedStringKey
    let detail: LocalizedStringKey

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.tint)
                .frame(width: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .accessibilityElement(children: .combine)
    }
}
