//
//  VehicleHome.swift
//  motlo
//
//  One vehicle under motlo's blue: its name and year (tap to switch, edit or
//  add) and the add menu in the bar; its plate on the left and how far it has
//  gone on the right, since when and how far this month (tap to update); then
//  the papers it has as rings, nearest end first, in equal columns (`PaperColumns`). As the page scrolls that part
//  goes up under the bar, which then shows the plate when there is room.
//  Below, on the canvas, the cards: what it cost (`SpendingCard`), what is coming up (reminders and document
//  ends, nearest first: all that are due or close, each with its one action,
//  then the next ones, and the way to the rest), and what was last written down.
//

import SwiftData
import SwiftUI

struct VehicleHome: View {
    let vehicle: Vehicle
    let vehicles: [Vehicle]
    @Binding var selectedVehicleID: String

    @Environment(\.modelContext) private var context
    @Environment(\.currency) private var currency
    @Environment(AppRouter.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let plateHeight: CGFloat = 34
    /// What the Garage shows of what is coming up, when nothing more is due.
    private static let comingUpCount = 3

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
                    SpendingCard(vehicle: vehicle)
                    comingUpSection(upcoming)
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
        .persistenceAlert($failure)
        .animation(reduceMotion ? nil : .default, value: records.map(\.id))
        .animation(reduceMotion ? nil : .default, value: upcoming.map(\.id))
    }

    // MARK: - Coming up

    /// Everything due or close, each with its one action; then, up to
    /// `comingUpCount` rows, the reminders that come after. A paper further
    /// off is already in the header's pills, so it waits there until it is close.
    @ViewBuilder
    private func comingUpSection(_ all: [UpcomingItem]) -> some View {
        let items = all.filter { item in
            if case .reminder = item { return true }
            return item.status <= .soon
        }
        let urgent = items.filter { $0.status <= .soon }
        let later = items.filter { $0.status == .upcoming }
        let shown = urgent + later.prefix(max(0, Self.comingUpCount - urgent.count))
        CardSection(title: "Coming Up") {
            if !all.isEmpty || !(vehicle.reminders ?? []).isEmpty {
                NavigationLink("All", value: Route.reminders(vehicle))
            }
        } content: {
            if items.isEmpty && !all.isEmpty {
                EmptyRow(title: "Nothing due in the next 30 days",
                         detail: "Your papers' ends are in the header. Add a reminder for a service or a tax.",
                         action: "Add Reminder") { router.sheet = .reminder(vehicle, .maintenance) }
            } else if items.isEmpty {
                EmptyRow(title: "Nothing to remind you of yet",
                         detail: "Add a reminder for a service or a tax: motlo reminds you before it's due.",
                         action: "Add Reminder") { router.sheet = .reminder(vehicle, .maintenance) }
            } else {
                Rows(shown) { item in
                    AttentionRow(item: item, isUrgent: item.status <= .soon) { act(on: item) }
                }
            }
        }
    }

    /// A reminder is completed by writing down what was done; a policy or an
    /// inspection is renewed.
    private func act(on item: UpcomingItem) {
        switch item {
        case let .reminder(reminder): router.sheet = .completing(reminder)
        case let .document(document): router.sheet = .renewing(document)
        }
    }

    // MARK: - Recent

    /// Everything written down, newest first. A bare reading has nothing more to open.
    @ViewBuilder
    private func recentSection(_ records: [VehicleRecord]) -> some View {
        CardSection(title: "Recent Records") {
            if !records.isEmpty {
                Button("All") { router.tab = .records }
            }
        } content: {
            if records.isEmpty {
                EmptyRow(title: "Nothing written down yet",
                         detail: "Fuel, service, insurance — everything you pay for and do for this car.",
                         action: "Add Expense") { router.sheet = .expense(vehicle) }
            } else {
                Rows(records) { record in
                    let label = RecordRow(record: record)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 11)
                        .contentShape(.rect)
                    if record.kind == .odometer {
                        label.contextMenu { deleteButton(record) }
                    } else {
                        NavigationLink(value: record) { label }
                            .buttonStyle(.plain)
                            .contextMenu { deleteButton(record) }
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
    /// with since when and how far this month; then the papers. It scrolls up under the bar and is let
    /// go only open or closed.
    private var header: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .center, spacing: 12) {
                plate
                Spacer(minLength: 12)
                odometer
            }
            PaperColumns(vehicle: vehicle)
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

    /// Gone under the bar: the bar shows the plate instead.
    private var isCollapsed: Bool { headerFrame.height > 0 && collapse > headerFrame.height - 12 }

    /// Once the header has gone, the plate, small in the middle of the bar:
    /// which car this is reads at a glance. Without a plate, the reading,
    /// which opens the odometer form.
    @ViewBuilder
    private var compactTitle: some View {
        Group {
            if let plate = vehicle.plate {
                // The plate's lettering in the bar's own white, on the same faint
                // ground as the header's discs and the add button: a white plate
                // stood out from the bar like a sticker. Not in a ViewThatFits:
                // the bar offers it no width to measure, so it hid.
                Text(verbatim: plate)
                    .font(.custom(PlateView.fontName, size: 15, relativeTo: .subheadline))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(.white.opacity(0.16), in: .rect(cornerRadius: 6, style: .continuous))
                    .accessibilityLabel(Text("Plate \(plate)"))
            } else {
                Button { router.sheet = .odometer(vehicle) } label: {
                    Text(verbatim: vehicle.odometer.map(vehicle.distanceUnit.format) ?? "")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .figure()
                        .lineLimit(1)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Odometer"))
                .accessibilityValue(Text(verbatim: vehicle.odometer.map(vehicle.distanceUnit.format) ?? ""))
                .accessibilityHint(Text("Updates the reading"))
            }
        }
        .opacity(isCollapsed ? 1 : 0)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: isCollapsed)
        .allowsHitTesting(isCollapsed)
        .accessibilityHidden(!isCollapsed)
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
            ToolbarItem(placement: .principal) { compactTitle }
                .sharedBackgroundVisibility(.hidden)
            ToolbarItem(placement: .topBarTrailing) { addButton.padding(.trailing, -10) }
                .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .topBarLeading) { switcher }
            ToolbarItem(placement: .principal) { compactTitle }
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
            Button { router.sheet = .vehicle(vehicle) } label: {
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
    /// day of the reading and how far it went this month. The whole of it
    /// opens the odometer form.
    private var odometer: some View {
        Button { router.sheet = .odometer(vehicle) } label: {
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

    /// The name with the switcher's chevrons, and under it the year (and the
    /// make and model when the name is a nickname): the vehicles, edit and add.
    private var switcher: some View {
        Menu {
            VehicleSwitcher(vehicles: vehicles, current: vehicle, selectedVehicleID: $selectedVehicleID)
            Divider()
            Button("Edit Vehicle", systemImage: "pencil") { router.sheet = .vehicle(vehicle) }
            Button("Add Vehicle", systemImage: "plus") { router.sheet = .vehicle(nil) }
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

/// Lets go of the header only open or closed, never halfway under the bar.
private struct HeaderSnap: ScrollTargetBehavior {
    let height: CGFloat

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        let offset = target.rect.minY
        guard height > 0, offset > 0, offset < height else { return }
        target.rect.origin.y = offset < height / 2 ? 0 : height
    }
}
