import SwiftData
import SwiftUI

struct GarageView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage(PreferenceKey.selectedVehicleID) private var selectedVehicleID = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppRouter.self) private var router

    var body: some View {
        NavigationStack {
            Group {
                if let vehicle = vehicles.selected(selectedVehicleID) {
                    VehicleHome(vehicle: vehicle, vehicles: vehicles, selectedVehicleID: $selectedVehicleID)
                        .id(vehicle.id)
                        .transition(.opacity)
                } else {
                    EmptyState(title: "Your garage is empty", systemImage: "car",
                               detail: "Add your car to keep track of what it costs.") {
                        Button("Add Vehicle") { router.sheet = .vehicle(nil) }.emptyStateAction()
                    }
                }
            }
            .pushDestinations()
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: selectedVehicleID)
        }
    }
}

struct VehicleHome: View {
    let vehicle: Vehicle
    let vehicles: [Vehicle]
    @Binding var selectedVehicleID: String

    @Environment(\.currency) private var currency
    @Environment(AppRouter.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let plateHeight: CGFloat = 34
    /// What the Garage shows of what is coming up, when nothing more is due.
    private static let comingUpCount = 3
    /// How far the blue reaches below the header, under the first card: the
    /// cards' 16pt gap and some 40pt of the card itself.
    private static let cardOverlap: CGFloat = 56

    @State private var scrollFrame: CGRect = .zero
    @State private var headerFrame: CGRect = .zero

    var body: some View {
        // Bare readings stay in Records: the latest is the header's number, and
        // each one would push an expense out of the five.
        let records = Array(vehicle.sortedRecords.lazy.filter { $0.kind != .odometer }.prefix(5))
        let upcoming = vehicle.upcoming

        ScrollView {
            VStack(spacing: 0) {
                // Scrolls up under the bar, which keeps the name and the add menu.
                header
                VStack(spacing: 16) {
                    // Rides up onto the blue's lower edge, joining the header
                    // to what is under it, as a bank's balance card does.
                    SpendingCard(vehicle: vehicle)
                        // Flattened first, so the shadow falls from the card's edge alone.
                        .compositingGroup()
                        .shadow(color: Color.brand.opacity(0.12), radius: 12, y: 4)
                    comingUpSection(upcoming)
                    recentSection(records)
                }
                .padding(.vertical, 16)
            }
            // Its own height first: offered the minimum below as a height, the
            // stack would squeeze the texts that may scale down (this month's
            // amount to 60%), and they would jump back whenever the keyboard
            // of a form over the Garage changed that minimum.
            .fixedSize(horizontal: false, vertical: true)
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
        .animation(reduceMotion ? nil : .default, value: records.map(\.id))
        .animation(reduceMotion ? nil : .default, value: upcoming.map(\.id))
    }

    // MARK: - Coming up

    /// Everything due or close, then the reminders after it up to
    /// `comingUpCount` rows. A document further off is in the Documents list, from the bar.
    @ViewBuilder
    private func comingUpSection(_ all: [UpcomingItem]) -> some View {
        let urgent = all.filter { $0.status <= .soon }
        let later = all.filter { item in
            if case .reminder = item { item.status == .upcoming } else { false }
        }
        let shown = urgent + later.prefix(max(0, Self.comingUpCount - urgent.count))
        CardSection(title: "Coming Up") {
            if !all.isEmpty || !(vehicle.reminders ?? []).isEmpty {
                NavigationLink("All", value: Route.reminders(vehicle))
            }
        } content: {
            if shown.isEmpty && !all.isEmpty {
                EmptyRow(title: "Nothing due in the next 30 days",
                         detail: "Add a reminder for a service or a tax: motlo reminds you before it's due.",
                         action: "Add Reminder") { router.sheet = .reminder(vehicle, .maintenance) }
            } else if shown.isEmpty {
                EmptyRow(title: "Nothing to remind you of yet",
                         detail: "Add a reminder for a service or a tax: motlo reminds you before it's due.",
                         action: "Add Reminder") { router.sheet = .reminder(vehicle, .maintenance) }
            } else {
                Rows(shown) { AttentionRow(item: $0) }
            }
        }
    }

    // MARK: - Recent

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
                Rows(records) { RecordLink(record: $0) }
            }
        }
    }
}

// MARK: - The header

extension VehicleHome {
    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            plate
            Spacer(minLength: 12)
            odometer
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
            // Into the safe areas too, as Apple's guidance has backgrounds do:
            // on iPhone Duo the status bar and the tab bar stand at the side and
            // the bar is shorter, and the blue still reaches every edge. It goes
            // on under the first card, which rides up onto it.
            Color.brand.frame(height: headerFrame.height + Self.cardOverlap + max(0, -collapse))
                .offset(y: Self.cardOverlap)
                .ignoresSafeArea(edges: [.horizontal, .top])
        }
    }

    /// How far the header has gone up under the bar: 0 open, its height
    /// closed, below 0 while the page is pulled down.
    private var collapse: CGFloat { scrollFrame.minY - headerFrame.minY }

    /// The add menu in a light circle rather than a blue bubble on the blue.
    @ToolbarContentBuilder
    private var bar: some ToolbarContent {
        if #available(iOS 26, *) {
            // Without its glass the item keeps the glass's inset; the name goes
            // back to the edge the plate and the cards share.
            ToolbarItem(placement: .topBarLeading) { switcher.padding(.leading, -10) }
                .sharedBackgroundVisibility(.hidden)
            ToolbarItem(placement: .topBarTrailing) { actions.padding(.trailing, -10) }
                .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .topBarLeading) { switcher }
            ToolbarItem(placement: .topBarTrailing) { actions }
        }
    }

    /// The car's papers and the add menu, in the same light circles. The
    /// papers are only a way there: when one ends, Coming Up says so.
    /// (2026-10-30: as a line in the header, a card, a line under the
    /// spending or a link by the plate, they crowded the header or repeated Coming Up.)
    private var actions: some View {
        HStack(spacing: 8) {
            NavigationLink(value: Route.documents(vehicle)) {
                circle("doc.text").accessibilityLabel(Text("Documents"))
            }
            .buttonStyle(.plain)
            AddMenu(vehicle: vehicle) {
                circle("plus").accessibilityLabel(Text("Add"))
            }
        }
    }

    private func circle(_ systemName: String) -> some View {
        Image(systemName: systemName)
            .font(.body.weight(.semibold))
            .foregroundStyle(.white)
            .frame(width: 34, height: 34)
            .background(.white.opacity(0.18), in: .circle)
            .contentShape(.circle)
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

    private var odometer: some View {
        Button { router.sheet = .odometer(vehicle) } label: {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(verbatim: vehicle.odometer?.formatted() ?? "—")
                    .font(.title.weight(.bold))
                    .foregroundStyle(.white)
                    .figure()
                    // A new reading rolls in, so the save is seen where it lands.
                    .contentTransition(.numericText(value: Double(vehicle.odometer ?? 0)))
                    .animation(reduceMotion ? nil : .snappy, value: vehicle.odometer)
                if vehicle.odometer != nil {
                    Text(verbatim: vehicle.distanceUnit.symbol)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.75))
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("Odometer"))
        .accessibilityValue(Text(verbatim: vehicle.odometer.map(vehicle.distanceUnit.format) ?? ""))
        .accessibilityHint(Text("Updates the reading"))
    }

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
