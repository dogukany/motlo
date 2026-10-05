//
//  VehicleHome.swift
//  motlo
//
//  One vehicle on motlo's blue: its name and plate, how far it has gone and
//  what it cost this month, then its latest expenses on the canvas and the way
//  to all of them. As the name scrolls away the bar takes it over, so you
//  always know which car you are looking at. Adding is the button in the corner.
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
    @State private var barShowsName = false

    private static let scrollSpace = "garage"

    var body: some View {
        let recent = Array(vehicle.sortedExpenses.prefix(5))

        ScrollView {
            VStack(spacing: 0) {
                hero
                recentSection(recent)
                    .padding(.top, 22)
                    // Room to scroll the last card clear of the add button.
                    .padding(.bottom, 92)
            }
        }
        .coordinateSpace(name: Self.scrollSpace)
        .background(Color.canvas)
        .safeAreaInset(edge: .top, spacing: 0) { bar }
        .overlay(alignment: .bottomTrailing) { addButton }
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(for: Expense.self) { ExpenseDetail(expense: $0) }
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
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .clipped()
        .background(Color.brand.ignoresSafeArea(edges: .top))
    }

    // MARK: - The hero

    private var hero: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .center, spacing: 14) {
                Menu {
                    VehicleSwitcher(vehicles: vehicles, current: vehicle, selectedVehicleID: $selectedVehicleID)
                    Divider()
                    Button("Edit Vehicle", systemImage: "pencil") { sheet = .vehicle(vehicle) }
                    Button("Add Vehicle", systemImage: "plus") { sheet = .vehicle(nil) }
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
            dials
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

    /// The name with the switcher's chevrons, and under it the make, model and year.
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
            if !vehicle.subtitle.isEmpty {
                Text(vehicle.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.8))
                    .lineLimit(1)
            }
        }
        .contentShape(.rect)
    }

    /// How far it has gone, and this month against the last.
    private var dials: some View {
        let now = Date.now
        let lastMonth = Calendar.current.date(byAdding: .month, value: -1, to: now) ?? now
        let currency = vehicle.currencyCode
        let previous = "\(lastMonth.formatted(.dateTime.month(.wide))) "
            + Money.format(vehicle.spent(inMonthOf: lastMonth), currency: currency)
        return HStack(spacing: 10) {
            Button { sheet = .vehicle(vehicle) } label: {
                Dial(symbol: "gauge.with.dots.needle.33percent",
                     title: String(localized: "Odometer"),
                     value: vehicle.odometer.map(Distance.format) ?? String(localized: "Not set"),
                     caption: vehicle.lastReadingDate?.short)
            }
            .buttonStyle(.plain)
            Dial(symbol: "creditcard",
                 title: now.formatted(.dateTime.month(.wide)),
                 value: Money.format(vehicle.spent(inMonthOf: now), currency: currency),
                 caption: previous)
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

    private var addButton: some View {
        Button { sheet = .expense(vehicle) } label: {
            AddButtonLabel()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Add Expense"))
        .padding(.trailing, 20)
        .padding(.bottom, 12)
    }
}
