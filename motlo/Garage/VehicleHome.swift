//
//  VehicleHome.swift
//  motlo
//
//  One vehicle under a fixed strip of motlo's blue: its name (tap to switch,
//  edit or add) and the add menu in the bar; its plate on the left and how
//  far it has gone on the right (tap to update); and under a hairline this
//  month and last.
//  Below, on the canvas, the cards scroll under it: what is coming up
//  (reminders and policy ends, nearest first: all that are due or close, each
//  with its one action, then the next ones, and the way to the rest), and what
//  was last written down.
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

    private static let plateHeight: CGFloat = 34
    /// What the Garage shows of what is coming up, when nothing more is due.
    private static let comingUpCount = 3

    var body: some View {
        let records = vehicle.recentRecords(limit: 5)
        let upcoming = vehicle.upcoming

        ScrollView {
            VStack(spacing: 16) {
                comingUpSection(upcoming)
                recentSection(records)
            }
            .padding(.top, 16)
            .padding(.bottom, 16)
        }
        .background(Color.canvas)
        // The header stays put; only the cards scroll, under it.
        .safeAreaInset(edge: .top, spacing: 0) { header }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { bar }
        .toolbarBackground(Color.brand, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .background(LightStatusBar())
        .navigationDestination(for: Expense.self) { ExpenseDetail(expense: $0) }
        .navigationDestination(for: Policy.self) { PolicyDetail(policy: $0) }
        .navigationDestination(for: Reminder.self) { ReminderDetail(reminder: $0) }
        .navigationDestination(for: UpcomingItem.self) { item in
            switch item {
            case let .policy(policy): PolicyDetail(policy: policy)
            case let .reminder(reminder): ReminderDetail(reminder: reminder)
            }
        }
        .animation(reduceMotion ? nil : .default, value: records.map(\.id))
        .animation(reduceMotion ? nil : .default, value: upcoming.map(\.id))
    }

    // MARK: - The header

    /// Under the bar (the name, which is the vehicle menu, and the add menu),
    /// the plate on the left and how far it has gone on the right, large, with
    /// the way to update it; and under a hairline, this month and last. Fixed at
    /// the top.
    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .bottom, spacing: 12) {
                plate
                Spacer(minLength: 12)
                odometer
            }
            VStack(alignment: .leading, spacing: 10) {
                Rectangle().fill(.white.opacity(0.25)).frame(height: 1)
                months
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 16)
        // Short lines of chrome: past this size they would only cut each other short.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .background(Color.brand.ignoresSafeArea(edges: .top))
    }

    /// The same bar as every tab's, on the blue: the vehicle menu where a back
    /// button would be, the add menu where every tab has it.
    @ToolbarContentBuilder
    private var bar: some ToolbarContent {
        if #available(iOS 26, *) {
            // Without its glass the item keeps the glass's inset; the name goes
            // back to the edge the plate and the cards share.
            ToolbarItem(placement: .topBarLeading) { switcher.padding(.leading, -10) }
                .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .topBarLeading) { switcher }
        }
        ToolbarItem(placement: .topBarTrailing) {
            AddMenu(vehicle: vehicle) { Label("Add", systemImage: "plus") }
        }
    }

    @ViewBuilder
    private var plate: some View {
        if let plate = vehicle.plate {
            PlateView(text: plate, height: Self.plateHeight)
        } else {
            Button { sheet = .vehicle(vehicle) } label: {
                Label("Add Plate", systemImage: "plus")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: Self.plateHeight * PlateView.aspectRatio, height: Self.plateHeight)
                    .overlay {
                        RoundedRectangle(cornerRadius: Self.plateHeight * 0.16)
                            .strokeBorder(.white.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [5, 3]))
                    }
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }

    /// The reading large, right-aligned, with the way to update it under it.
    /// Reminders count down by it, so the whole block updates it.
    private var odometer: some View {
        Button { sheet = .odometer(vehicle) } label: {
            VStack(alignment: .trailing, spacing: 0) {
                Text(verbatim: vehicle.odometer.map(Distance.format) ?? "—")
                    .font(.title.weight(.bold))
                    .foregroundStyle(.white)
                    .figure()
                    .minimumScaleFactor(0.6)
                Label {
                    if vehicle.odometer == nil { Text("Add Reading") } else { Text("Update") }
                } icon: {
                    Image(systemName: "pencil")
                }
                .font(.footnote.weight(.medium))
                .foregroundStyle(.white.opacity(0.85))
            }
            .lineLimit(1)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("Odometer"))
        .accessibilityHint(Text("Updates the reading"))
    }

    /// "Ekim ₺30.390   Eylül ₺0": this month and last, side by side.
    private var months: some View {
        let now = Date.now
        let lastMonth = Calendar.current.date(byAdding: .month, value: -1, to: now) ?? now
        return HStack(spacing: 18) {
            ForEach([now, lastMonth], id: \.self) { month in
                HStack(spacing: 5) {
                    Text(verbatim: month.formatted(.dateTime.month(.wide)))
                        .foregroundStyle(.white.opacity(0.75))
                    Text(verbatim: Money.format(vehicle.spent(inMonthOf: month), currency: vehicle.currencyCode))
                        .fontWeight(.semibold)
                        .foregroundStyle(.white)
                        .figure()
                }
                .accessibilityElement(children: .combine)
            }
        }
        .font(.subheadline)
        .lineLimit(1)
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
                    .font(.headline)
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

    // MARK: - Coming up

    /// Everything due or close, each with its one action; then, up to
    /// `comingUpCount` rows, what comes after.
    @ViewBuilder
    private func comingUpSection(_ items: [UpcomingItem]) -> some View {
        let reading = vehicle.odometer
        let urgent = items.filter { $0.status(odometer: reading) <= .soon }
        let later = items.filter { $0.status(odometer: reading) == .upcoming }
        let shown = urgent + later.prefix(max(0, Self.comingUpCount - urgent.count))
        CardSection(title: "Coming Up") {
            if !items.isEmpty || !(vehicle.reminders ?? []).isEmpty {
                NavigationLink("All") { RemindersList(vehicle: vehicle) }
            }
        } content: {
            if items.isEmpty {
                EmptyRow(title: "Nothing to remind you of yet",
                         detail: "Add a policy, or a reminder for an inspection, a tax or a service: motlo reminds you before it's due.",
                         action: "Add Reminder") { sheet = .reminder(vehicle, .inspection) }
            } else {
                Rows(shown) { item in
                    AttentionRow(item: item, odometer: reading,
                                 isUrgent: item.status(odometer: reading) <= .soon) { act(on: item) }
                }
            }
        }
    }

    /// A reminder is done by writing down what it cost; a policy is renewed.
    private func act(on item: UpcomingItem) {
        switch item {
        case let .reminder(reminder): sheet = .completing(reminder)
        case let .policy(policy): sheet = .renewing(policy)
        }
    }

    // MARK: - Recent

    /// Expenses and readings, newest first.
    @ViewBuilder
    private func recentSection(_ records: [RecentRecord]) -> some View {
        CardSection(title: "Recent Records") {
            if !records.isEmpty {
                Button("All") { tab = .expenses }
            }
        } content: {
            if records.isEmpty {
                EmptyRow(title: "No expenses yet",
                         detail: "Fuel, service, insurance — everything you pay for this car.",
                         action: "Add Expense") { sheet = .expense(vehicle) }
            } else {
                Rows(records) { record in
                    switch record {
                    case let .expense(expense):
                        NavigationLink(value: expense) {
                            ExpenseRow(expense: expense)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 11)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .contextMenu { deleteButton(expense) }
                    case let .reading(reading):
                        ReadingRow(reading: reading)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 11)
                            .contentShape(.rect)
                            .contextMenu { deleteButton(reading) }
                    }
                }
            }
        }
    }

    private func deleteButton(_ model: some PersistentModel) -> some View {
        Button("Delete", systemImage: "trash", role: .destructive) {
            context.delete(model)
            try? context.save()
        }
    }
}
