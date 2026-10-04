//
//  VehicleHome.swift
//  motlo
//
//  One vehicle on motlo's blue: its name and plate, how far it has gone and
//  what it cost this month, then the year's breakdown and the latest expenses
//  on the canvas. As the name scrolls away the bar takes it over, so you always
//  know which car you are looking at. A vehicle the free plan doesn't cover is
//  readable; changing it opens the paywall. Deleting is always allowed.
//

import SwiftData
import SwiftUI

struct VehicleHome: View {
    let vehicle: Vehicle
    let vehicles: [Vehicle]
    let isLocked: Bool
    @Binding var selectedVehicleID: String
    @Binding var sheet: GarageSheet?

    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(PremiumStore.self) private var premium
    @AppStorage("selectedTab") private var tab = RootTab.garage
    @AppStorage("expensesVehicleID") private var expensesVehicleID = ""
    @State private var barShowsName = false
    @State private var confirmingDeletion = false

    private static let scrollSpace = "garage"

    var body: some View {
        let entries = vehicle.spending
        let now = Date.now
        let lastMonthDate = Calendar.current.date(byAdding: .month, value: -1, to: now) ?? now
        let thisMonth = Spending.totals(Spending.within(entries, same: .month, as: now))[vehicle.currencyCode] ?? 0
        let lastMonth = Spending.totals(Spending.within(entries, same: .month, as: lastMonthDate))[vehicle.currencyCode] ?? 0
        let year = Spending.within(entries, same: .year, as: now)
        let recent = Array(vehicle.sortedExpenses.prefix(5))

        ScrollView {
            VStack(spacing: 0) {
                hero(thisMonth: thisMonth, lastMonth: lastMonth, now: now, lastMonthDate: lastMonthDate)
                VStack(spacing: 22) {
                    if !year.isEmpty {
                        CardSection(title: "This Year") {
                            YearCard(shares: Spending.breakdown(year, currency: vehicle.currencyCode),
                                     currency: vehicle.currencyCode)
                        }
                    }
                    recentSection(recent)
                }
                .padding(.top, 22)
                .padding(.bottom, 32)
            }
        }
        .coordinateSpace(name: Self.scrollSpace)
        .background(Color.canvas)
        .safeAreaInset(edge: .top, spacing: 0) { bar }
        .toolbar(.hidden, for: .navigationBar)
        .confirmationDialog("Delete this vehicle?", isPresented: $confirmingDeletion, titleVisibility: .visible) {
            Button("Delete Vehicle and Expenses", role: .destructive) {
                context.delete(vehicle)
                try? context.save()
            }
        } message: {
            Text("Its expenses are deleted too, on every device that syncs with it.")
        }
        .toolbarColorScheme(.dark, for: .navigationBar)
        .animation(reduceMotion ? nil : .default, value: recent.map(\.id))
    }

    // MARK: - The bar

    /// Blue throughout, carrying motlo's colour up through the status bar. The
    /// name and plate arrive once the hero's name has tucked under it. Its
    /// height is fixed, so nothing below moves when they do.
    private var bar: some View {
        HStack(spacing: 10) {
            if barShowsName {
                HStack(spacing: 10) {
                    Text(vehicle.displayName)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    if let plate = vehicle.plate { PlateView(text: plate, height: 22) }
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            Spacer(minLength: 8)
            BarButton(systemImage: "gearshape", label: "Settings") { sheet = .settings }
            BarButton(systemImage: "plus", label: "Add Expense", prominent: true) {
                change { sheet = .expense(vehicle) }
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .clipped()
        .background(Color.brand.ignoresSafeArea(edges: .top))
    }

    // MARK: - The hero

    private func hero(thisMonth: Int, lastMonth: Int, now: Date, lastMonthDate: Date) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .center, spacing: 14) {
                Menu {
                    VehicleSwitcher(vehicles: vehicles, current: vehicle, selectedVehicleID: $selectedVehicleID)
                    Divider()
                    Button("Edit Vehicle", systemImage: "pencil") { change { sheet = .vehicle(vehicle) } }
                    Button("Add Vehicle", systemImage: "plus", action: addVehicle)
                    if isLocked {
                        // Its editor is behind the paywall, but removing your own data never is.
                        Button("Delete Vehicle", systemImage: "trash", role: .destructive) { confirmingDeletion = true }
                    }
                } label: {
                    identity
                }
                .accessibilityLabel(Text("Vehicle, \(vehicle.displayName)"))
                .accessibilityHint(Text("Switches vehicles"))
                .background {
                    GeometryReader { proxy in
                        Color.clear.preference(key: NameHiddenKey.self,
                                               value: proxy.frame(in: .named(Self.scrollSpace)).maxY < 8)
                    }
                }

                Spacer(minLength: 8)
                if let plate = vehicle.plate { PlateView(text: plate, height: 36) }
            }

            dials(thisMonth: thisMonth, lastMonth: lastMonth, now: now, lastMonthDate: lastMonthDate)
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .padding(.bottom, 24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            // Pulled down past the top, the blue grows with the pull rather than
            // showing the canvas behind it.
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

    /// How far it has gone, and this month against the last.
    private func dials(thisMonth: Int, lastMonth: Int, now: Date, lastMonthDate: Date) -> some View {
        let currency = vehicle.currencyCode
        let previous = "\(lastMonthDate.formatted(.dateTime.month(.wide))) \(Money.format(lastMonth, currency: currency))"
        return HStack(spacing: 10) {
            Button { change { sheet = .vehicle(vehicle) } } label: {
                Dial(symbol: "gauge.with.dots.needle.33percent",
                     title: String(localized: "Odometer"),
                     value: vehicle.odometer.map(Distance.format) ?? String(localized: "Not set"),
                     caption: vehicle.lastReadingDate?.short)
            }
            .buttonStyle(.plain)
            Dial(symbol: "creditcard",
                 title: now.formatted(.dateTime.month(.wide)),
                 value: Money.format(thisMonth, currency: currency),
                 caption: previous)
        }
    }

    /// The name with the switcher's chevrons, a lock when the plan doesn't cover
    /// it, and under it the make, model and year.
    private var identity: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(vehicle.displayName)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if isLocked {
                    Image(systemName: "lock.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.8))
                        .accessibilityLabel(Text("Locked"))
                }
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.7))
            }
            if !vehicle.subtitle.isEmpty {
                Text(vehicle.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.8))
                    .lineLimit(1)
            }
        }
        .contentShape(.rect)
    }

    // MARK: - Recent

    @ViewBuilder
    private func recentSection(_ expenses: [Expense]) -> some View {
        CardSection(title: "Recent Expenses") {
            if expenses.isEmpty {
                EmptyRow(title: "No expenses yet",
                         detail: "Fuel, service, insurance — everything you pay for this car.",
                         action: "Add Expense") { change { sheet = .expense(vehicle) } }
            } else {
                Rows(expenses) { expense in
                    Button { change { sheet = .editExpense(expense) } } label: {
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
                Button {
                    expensesVehicleID = vehicle.id.uuidString
                    tab = .expenses
                } label: {
                    MoreLabel(title: "See All")
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Actions

    /// Runs a change, or offers Pro when the plan doesn't cover this vehicle.
    private func change(_ action: () -> Void) {
        if isLocked { sheet = .paywall } else { action() }
    }

    /// The free plan keeps one vehicle; a second one is what Pro is for.
    private func addVehicle() {
        sheet = FreePlan.canAddVehicle(toExisting: vehicles.count, isPro: premium.isPro) ? .vehicle(nil) : .paywall
    }
}
