//
//  VehicleHome.swift
//  motlo
//
//  One vehicle under motlo's blue: its name and year (tap to switch, edit or
//  add) and the add menu in the bar; its plate on the left and how far it has
//  gone on the right, since when and how far this month (tap to update); and
//  under a hairline this month and last, and this year. As the page scrolls
//  that part goes up under the bar, which then shows the reading.
//  Below, on the canvas, the cards: the trip under way, if there is one, with
//  the way to end it; what is coming up (reminders and policy ends, nearest
//  first: all that are due or close, each with its one action, then the next
//  ones, and the way to the rest), the car's papers (the rest of its documents
//  behind "All"), and what was last written down.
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
    /// The papers the Garage shows; the rest are behind "All".
    private static let paperCount = 3

    /// Where the scroll view starts, under the bar, and where the header is
    /// and how tall: from them, how far it has gone up under the bar.
    @State private var scrollFrame: CGRect = .zero
    @State private var headerFrame: CGRect = .zero
    @State private var failure: PersistenceFailure?

    var body: some View {
        let records = vehicle.recentRecords(limit: 5)
        let upcoming = vehicle.upcoming

        ScrollView {
            VStack(spacing: 0) {
                // The header scrolls up under the bar, which keeps the name,
                // the add menu and, once it has gone, the reading.
                header
                VStack(spacing: 16) {
                    if let trip = vehicle.tripUnderWay { tripSection(trip) }
                    comingUpSection(upcoming)
                    papersSection
                    recentSection(records)
                }
                .padding(.vertical, 16)
            }
            // Tall enough for the header to go all the way under the bar, so it
            // is never left halfway even when there are few cards.
            .frame(minHeight: scrollFrame.height + headerFrame.height, alignment: .top)
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(HeaderSnap(height: headerFrame.height))
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { scrollFrame = $0 }
        .background(Color.canvas)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { bar }
        .toolbarBackground(Color.brand, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .background(LightStatusBar())
        .navigationDestination(for: Expense.self) { ExpenseDetail(expense: $0) }
        .navigationDestination(for: Document.self) { DocumentDetail(document: $0) }
        .navigationDestination(for: Reminder.self) { ReminderDetail(reminder: $0) }
        .navigationDestination(for: Trip.self) { TripDetail(trip: $0) }
        .navigationDestination(for: UpcomingItem.self) { item in
            switch item {
            case let .document(document): DocumentDetail(document: document)
            case let .reminder(reminder): ReminderDetail(reminder: reminder)
            }
        }
        .persistenceAlert($failure)
        .animation(reduceMotion ? nil : .default, value: records.map(\.id))
        .animation(reduceMotion ? nil : .default, value: upcoming.map(\.id))
    }

    // MARK: - Under way

    /// The trip under way, with the way to end it. What is written down
    /// meanwhile goes on it.
    private func tripSection(_ trip: Trip) -> some View {
        CardSection(title: "Under Way") {
            HStack(spacing: 12) {
                NavigationLink(value: trip) {
                    TripRow(trip: trip)
                        .padding(.leading, 16)
                        .padding(.vertical, 11)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                Button { sheet = .endingTrip(trip) } label: {
                    Text("End")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.canvas, in: .capsule)
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.brand)
                .padding(.trailing, 16)
            }
        }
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

    /// A reminder is done by writing down what it cost; a policy or an
    /// inspection is renewed.
    private func act(on item: UpcomingItem) {
        switch item {
        case let .reminder(reminder): sheet = .completing(reminder)
        case let .document(document): sheet = .renewing(document)
        }
    }

    // MARK: - Papers

    /// The car's own papers, the registration first, each with until when.
    /// Its policies are already under what is coming up; they, and every file
    /// kept with its records, are behind "All".
    private var papersSection: some View {
        let papers = vehicle.currentDocuments.filter { $0.kind != .insurance }
        return CardSection(title: "Documents") {
            NavigationLink("All") { DocumentsList(vehicle: vehicle) }
        } content: {
            if papers.isEmpty {
                EmptyRow(title: "No documents yet",
                         detail: "Your registration and other papers, your policies, and the files you keep with your records appear here.",
                         action: "Add Document") { sheet = .document(vehicle, .registration) }
            } else {
                Rows(Array(papers.prefix(Self.paperCount))) { paper in
                    NavigationLink { DocumentDetail(document: paper) } label: { PaperRow(document: paper) }
                        .buttonStyle(.plain)
                }
            }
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
            do {
                try context.deleteAndSave(model)
            } catch {
                failure = PersistenceFailure(error, action: .delete)
            }
        }
    }
}

// MARK: - The header

extension VehicleHome {
    /// Under the bar (the name and year, which are the vehicle menu, and the
    /// add menu), the plate on the left and how far it has gone on the right,
    /// with since when and how far this month; and under a hairline, this
    /// month and last, and this year. It scrolls up under the bar and is let
    /// go only open or closed.
    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                plate
                Spacer(minLength: 12)
                odometer
            }
            VStack(alignment: .leading, spacing: 10) {
                Rectangle().fill(.white.opacity(0.25)).frame(height: 1)
                totals
            }
        }
        // Fades as it goes under the bar.
        .opacity(1 - min(1, max(0, collapse) / max(1, headerFrame.height * 0.6)))
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 16)
        // Short lines of chrome: past this size they would only cut each other short.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { headerFrame = $0 }
        .background(alignment: .bottom) {
            // Pulled down, the blue stretches with it instead of showing the canvas.
            Color.brand.frame(height: headerFrame.height + max(0, -collapse))
        }
    }

    /// How far the header has gone up under the bar: 0 open, its height
    /// closed, below 0 while the page is pulled down.
    private var collapse: CGFloat { scrollFrame.minY - headerFrame.minY }

    /// Gone under the bar: the bar shows the reading instead.
    private var isCollapsed: Bool { headerFrame.height > 0 && collapse > headerFrame.height - 12 }

    /// The reading, small in the middle of the bar once the header has gone.
    private var compactOdometer: some View {
        Button { sheet = .odometer(vehicle) } label: {
            Text(verbatim: vehicle.odometer.map(vehicle.distanceUnit.format) ?? "")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .figure()
                .lineLimit(1)
        }
        .buttonStyle(.plain)
        .opacity(isCollapsed ? 1 : 0)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: isCollapsed)
        .allowsHitTesting(isCollapsed)
        .accessibilityHidden(!isCollapsed)
        .accessibilityLabel(Text("Odometer"))
        .accessibilityValue(Text(verbatim: vehicle.odometer.map(vehicle.distanceUnit.format) ?? ""))
        .accessibilityHint(Text("Updates the reading"))
    }

    /// The same bar as every tab's, on the blue: the vehicle menu where a back
    /// button would be, the add menu where every tab has it, in a light circle
    /// rather than a blue bubble on the blue.
    @ToolbarContentBuilder
    private var bar: some ToolbarContent {
        if #available(iOS 26, *) {
            // Without its glass the item keeps the glass's inset; the name goes
            // back to the edge the plate and the cards share.
            ToolbarItem(placement: .topBarLeading) { switcher.padding(.leading, -10) }
                .sharedBackgroundVisibility(.hidden)
            ToolbarItem(placement: .principal) { compactOdometer }
                .sharedBackgroundVisibility(.hidden)
            ToolbarItem(placement: .topBarTrailing) { addButton.padding(.trailing, -10) }
                .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .topBarLeading) { switcher }
            ToolbarItem(placement: .principal) { compactOdometer }
            ToolbarItem(placement: .topBarTrailing) { addButton }
        }
    }

    private var addButton: some View {
        AddMenu(vehicle: vehicle) {
            Image(systemName: "plus")
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(.white.opacity(0.18), in: .circle)
                .contentShape(.circle)
                .accessibilityLabel(Text("Add"))
        }
    }

    @ViewBuilder
    private var plate: some View {
        if let plate = vehicle.plate {
            PlateView(text: plate, height: Self.plateHeight, outlined: false)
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

    /// "Odometer ✎", the reading large with its unit muted, and under it the
    /// day of the reading and how far it went this month. Reminders count down
    /// by it, so the whole of it updates it.
    private var odometer: some View {
        Button { sheet = .odometer(vehicle) } label: {
            VStack(alignment: .trailing, spacing: 2) {
                HStack(spacing: 4) {
                    Text("Odometer")
                    Image(systemName: "pencil")
                }
                .font(.caption)
                .foregroundStyle(.white.opacity(0.75))
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(verbatim: vehicle.odometer?.formatted() ?? "—")
                        .font(.title.weight(.bold))
                        .foregroundStyle(.white)
                        .figure()
                    if vehicle.odometer != nil {
                        Text(verbatim: vehicle.distanceUnit.symbol)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.75))
                    }
                }
                .minimumScaleFactor(0.6)
                if let since = odometerSince {
                    Text(verbatim: since)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.75))
                        .figure()
                }
            }
            .lineLimit(1)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("Odometer"))
        .accessibilityValue(Text(verbatim: [vehicle.odometer.map(vehicle.distanceUnit.format), odometerSince]
            .compactMap { $0 }
            .joined(separator: ", ")))
        .accessibilityHint(Text("Updates the reading"))
    }

    /// "23 Oct · +1,240 km this month": how current the reading is, and how far
    /// the car went this month when there is a reading from before it.
    private var odometerSince: String? {
        let now = Date.now
        let driven = vehicle.distance(inMonthOf: now).flatMap { $0 > 0 ? $0 : nil }
            .map { String(localized: "+\(vehicle.distanceUnit.format($0)) this month") }
        let parts = [vehicle.odometerDate?.short, driven].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// This month and last side by side on the left, under the plate; this
    /// year on the right, under the reading. Each its name small over the amount.
    private var totals: some View {
        let now = Date.now
        let lastMonth = Calendar.current.date(byAdding: .month, value: -1, to: now) ?? now
        return HStack(alignment: .top, spacing: 24) {
            total(now.formatted(.dateTime.month(.wide)), vehicle.spent(inMonthOf: now))
            total(lastMonth.formatted(.dateTime.month(.wide)), vehicle.spent(inMonthOf: lastMonth))
            Spacer(minLength: 0)
            total(now.formatted(.dateTime.year()), vehicle.spent(inYearOf: now), alignment: .trailing)
        }
    }

    private func total(_ title: String, _ totals: [String: Int], alignment: HorizontalAlignment = .leading) -> some View {
        VStack(alignment: alignment, spacing: 1) {
            Text(verbatim: title)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.75))
            Text(verbatim: Money.format(totals, fallback: vehicle.defaultCurrencyCode))
                .font(.headline)
                .foregroundStyle(.white)
                .figure()
                .minimumScaleFactor(0.7)
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    /// The name with the switcher's chevrons, and under it the year (and the
    /// make and model when the name is a nickname): the vehicles, edit and add.
    private var switcher: some View {
        Menu {
            VehicleSwitcher(vehicles: vehicles, current: vehicle, selectedVehicleID: $selectedVehicleID)
            Divider()
            Button("Edit Vehicle", systemImage: "pencil") { sheet = .vehicle(vehicle) }
            Button("Add Vehicle", systemImage: "plus") { sheet = .vehicle(nil) }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 5) {
                    Text(verbatim: vehicle.displayName)
                        .font(.headline)
                        .foregroundStyle(.white)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.7))
                }
                if let subtitle = vehicle.subtitle.nonEmpty {
                    Text(verbatim: subtitle)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.75))
                }
            }
            .lineLimit(1)
            .contentShape(.rect)
        }
        .accessibilityLabel(Text("Vehicle, \(vehicle.displayName)"))
        .accessibilityHint(Text("Switches vehicles"))
    }
}

/// A paper: what it is, its number, and until when; the date in colour once
/// it is close or past.
private struct PaperRow: View {
    let document: Document

    var body: some View {
        HStack(spacing: 12) {
            RowIcon(systemName: document.systemImage)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: document.displayTitle)
                    .font(.subheadline.weight(.semibold))
                if let number = document.number?.nonEmpty {
                    Text(verbatim: number)
                        .font(.footnote)
                        .foregroundStyle(Color.inkMuted)
                }
            }
            .lineLimit(1)
            Spacer(minLength: 8)
            if let end = document.validUntil {
                Text(verbatim: end.short)
                    .font(.footnote)
                    .foregroundStyle(Due.status(daysLeft: Due.daysLeft(until: end, now: .now)).style)
                    .figure()
                    .lineLimit(1)
            }
        }
        .foregroundStyle(Color.ink)
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// Lets go of the header only open or closed, never halfway under the bar.
private struct HeaderSnap: ScrollTargetBehavior {
    let height: CGFloat

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        let offset = target.rect.minY
        guard height > 0, offset > 0, offset < height else { return }
        target.rect.origin.y = offset < height / 2 ? 0 : height
    }
}
