//
//  VehicleHome.swift
//  motlo
//
//  One vehicle under a compact strip of motlo's blue: its plate and what this
//  month has cost, then its name (tap to switch, edit or add) and how far it
//  has gone and what last month cost. Below, on the canvas, what is coming up,
//  the nearest first: each current policy's end and every open reminder. Then
//  its latest expenses and the way to all of them. Once the strip scrolls away a
//  slim bar slides in with the plate, the name and the month, so you always know
//  which car you are looking at. The button in the corner adds an expense, a
//  reading, a policy or a reminder.
//

import SwiftData
import SwiftUI

struct VehicleHome: View {
    let vehicle: Vehicle
    let vehicles: [Vehicle]
    @Binding var selectedVehicleID: String
    @Binding var sheet: GarageSheet?

    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("selectedTab") private var tab = RootTab.garage
    @State private var barShows = false

    private static let scrollSpace = "garage"
    private static let barHeight: CGFloat = 52

    var body: some View {
        let recent = Array(vehicle.sortedExpenses.prefix(5))
        let upcoming = vehicle.upcoming

        ScrollView {
            VStack(spacing: 0) {
                header
                VStack(spacing: 22) {
                    upcomingSection(upcoming)
                    recentSection(recent)
                }
                .padding(.top, 22)
                // Room to scroll the last card clear of the add button.
                .padding(.bottom, 92)
            }
        }
        .coordinateSpace(name: Self.scrollSpace)
        .background(Color.canvas)
        // Nothing but the blue under the status bar, whatever scrolls beneath it.
        .safeAreaInset(edge: .top, spacing: 0) {
            Color.clear.frame(height: 0).background(Color.brand.ignoresSafeArea(edges: .top))
        }
        .overlay(alignment: .top) {
            if barShows {
                bar.transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .overlay(alignment: .bottomTrailing) { addButton }
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: Expense.self) { ExpenseDetail(expense: $0) }
        .navigationDestination(for: Policy.self) { PolicyDetail(policy: $0) }
        .navigationDestination(for: Reminder.self) { ReminderDetail(reminder: $0) }
        .animation(reduceMotion ? nil : .default, value: recent.map(\.id))
        .animation(reduceMotion ? nil : .default, value: upcoming.map(\.id))
    }

    // MARK: - The header

    /// The plate and this month, then the name and the rest. It scrolls with the
    /// cards; pulled down past the top, the blue grows with the pull.
    private var header: some View {
        VStack(spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                plate
                Spacer(minLength: 8)
                monthTotal
            }
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                switcher
                Spacer(minLength: 8)
                Text(verbatim: facts)
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.8))
                    .figure()
                    .lineLimit(1)
                    .layoutPriority(1)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 16)
        // Two short lines of chrome: past this size they would only cut each other short.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .background {
            GeometryReader { proxy in
                let frame = proxy.frame(in: .named(Self.scrollSpace))
                let pulled = max(0, frame.minY)
                Color.brand
                    .frame(height: proxy.size.height + pulled)
                    .offset(y: -pulled)
                    .preference(key: HeaderHiddenKey.self, value: frame.maxY < Self.barHeight)
            }
        }
        .onPreferenceChange(HeaderHiddenKey.self) { hidden in
            guard hidden != barShows else { return }
            guard !reduceMotion else { return barShows = hidden }
            withAnimation(.snappy(duration: 0.25)) { barShows = hidden }
        }
    }

    /// The header in one line, for once it has scrolled away.
    private var bar: some View {
        HStack(spacing: 10) {
            if let plate = vehicle.plate { PlateView(text: plate, height: 24) }
            Text(verbatim: vehicle.displayName)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
            Spacer(minLength: 8)
            Text(verbatim: Money.format(vehicle.spent(inMonthOf: .now), currency: vehicle.currencyCode))
                .font(.headline)
                .figure()
                .lineLimit(1)
        }
        .foregroundStyle(.white)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .padding(.horizontal, 20)
        .frame(height: Self.barHeight)
        .background(Color.brand)
        .accessibilityElement(children: .combine)
    }

    /// The plate, or where it goes until one is typed in.
    @ViewBuilder
    private var plate: some View {
        if let plate = vehicle.plate {
            PlateView(text: plate, height: 32)
        } else {
            Button { sheet = .vehicle(vehicle) } label: {
                Label("Add Plate", systemImage: "plus")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 32 * PlateView.aspectRatio, height: 32)
                    .overlay {
                        RoundedRectangle(cornerRadius: 32 * 0.16)
                            .strokeBorder(.white.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [5, 3]))
                    }
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }

    /// What this month has cost, under the month's name.
    private var monthTotal: some View {
        let now = Date.now
        return VStack(alignment: .trailing, spacing: 1) {
            Text(verbatim: now.formatted(.dateTime.month(.wide)))
                .font(.caption2.weight(.semibold))
                .textCase(.uppercase)
                .kerning(0.6)
                .foregroundStyle(.white.opacity(0.78))
            Text(verbatim: Money.format(vehicle.spent(inMonthOf: now), currency: vehicle.currencyCode))
                .font(.title2.weight(.bold))
                .foregroundStyle(.white)
                .figure()
                .minimumScaleFactor(0.6)
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    /// The name with the switcher's chevrons: the vehicles, edit and add.
    private var switcher: some View {
        Menu {
            VehicleSwitcher(vehicles: vehicles, current: vehicle, selectedVehicleID: $selectedVehicleID)
            Divider()
            Button("Edit Vehicle", systemImage: "pencil") { sheet = .vehicle(vehicle) }
            Button("Add Vehicle", systemImage: "plus") { sheet = .vehicle(nil) }
        } label: {
            HStack(spacing: 5) {
                Text(verbatim: vehicle.displayName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.7))
            }
            .contentShape(.rect)
        }
        .accessibilityLabel(Text("Vehicle, \(vehicle.displayName)"))
        .accessibilityHint(Text("Switches vehicles"))
    }

    /// "48.900 km · Eylül ₺0": how far it has gone, and last month.
    private var facts: String {
        let lastMonth = Calendar.current.date(byAdding: .month, value: -1, to: .now) ?? .now
        let previous = "\(lastMonth.formatted(.dateTime.month(.wide))) "
            + Money.format(vehicle.spent(inMonthOf: lastMonth), currency: vehicle.currencyCode)
        return [vehicle.odometer.map(Distance.format), previous].compactMap { $0 }.joined(separator: " · ")
    }

    // MARK: - Coming up

    /// Policies ending and reminders due, the nearest first.
    @ViewBuilder
    private func upcomingSection(_ items: [UpcomingItem]) -> some View {
        CardSection(title: "Reminders") {
            if items.isEmpty {
                EmptyRow(title: "Nothing to remind you of yet",
                         detail: "Add a policy, or a reminder for an inspection, a tax or a service: motlo reminds you before it's due.",
                         action: "Add Reminder") { sheet = .reminder(vehicle) }
            } else {
                Rows(items) { item in
                    link(to: item) {
                        UpcomingRow(item: item, odometer: vehicle.odometer)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 11)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private func link(to item: UpcomingItem, @ViewBuilder label: () -> some View) -> some View {
        switch item {
        case let .policy(policy): NavigationLink(value: policy, label: label)
        case let .reminder(reminder): NavigationLink(value: reminder, label: label)
        }
    }

    // MARK: - Recent

    @ViewBuilder
    private func recentSection(_ expenses: [Expense]) -> some View {
        CardSection(title: "Recent") {
            if expenses.isEmpty {
                EmptyRow(title: "No expenses yet",
                         detail: "Fuel, service, insurance — everything you pay for this car.",
                         action: "Add Expense") { sheet = .expense(vehicle) }
            } else {
                Rows(expenses) { expense in
                    NavigationLink(value: expense) {
                        ExpenseRow(expense: expense)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 11)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            context.delete(expense)
                            try? context.save()
                        }
                    }
                }
                Divider().padding(.leading, 16)
                Button { tab = .expenses } label: {
                    MoreLabel(title: "See All")
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// What there is to write down for the car: an expense, the odometer, a
    /// policy or a reminder.
    private var addButton: some View {
        Menu {
            Button("Expense", systemImage: "creditcard") { sheet = .expense(vehicle) }
            Button("Odometer", systemImage: "gauge.with.dots.needle.33percent") { sheet = .odometer(vehicle) }
            Button("Policy", systemImage: "shield") { sheet = .policy(vehicle) }
            Button("Reminder", systemImage: "bell") { sheet = .reminder(vehicle) }
        } label: {
            AddButtonLabel()
        }
        .accessibilityLabel(Text("Add"))
        .padding(.trailing, 20)
        .padding(.bottom, 12)
    }
}
