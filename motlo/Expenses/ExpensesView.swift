//
//  ExpensesView.swift
//  motlo
//
//  Every expense, newest month first with the month's total in its header.
//  Narrowed by vehicle (when there is more than one) and by category. Totals in
//  different currencies stay apart: "₺3.110 + €120".
//

import SwiftData
import SwiftUI

private enum ExpensesSheet: Identifiable {
    case add(Vehicle)
    case edit(Expense)
    case paywall

    var id: String {
        switch self {
        case let .add(vehicle): "add-\(vehicle.id)"
        case let .edit(expense): "edit-\(expense.id)"
        case .paywall: "paywall"
        }
    }
}

struct ExpensesView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @Query(sort: [SortDescriptor(\Expense.date, order: .reverse), SortDescriptor(\Expense.createdAt, order: .reverse)])
    private var expenses: [Expense]
    @AppStorage("expensesVehicleID") private var vehicleFilter = ""
    @AppStorage("selectedVehicleID") private var selectedVehicleID = ""
    @AppStorage("selectedTab") private var tab = RootTab.garage
    @Environment(\.modelContext) private var context
    @Environment(PremiumStore.self) private var premium
    @State private var category: ExpenseCategory?
    @State private var sheet: ExpensesSheet?

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Expenses")
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Add Expense", systemImage: "plus", action: add)
                            .disabled(vehicles.isEmpty)
                    }
                }
                .sheet(item: $sheet) { sheet in
                    switch sheet {
                    case let .add(vehicle): ExpenseEditor(vehicle: vehicle, expense: nil)
                    case let .edit(expense):
                        if let vehicle = expense.vehicle { ExpenseEditor(vehicle: vehicle, expense: expense) }
                    case .paywall: PaywallView()
                    }
                }
        }
    }

    @ViewBuilder
    private var content: some View {
        if expenses.isEmpty {
            empty
        } else {
            List {
                Section {
                    filters
                }
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 4, leading: 20, bottom: 4, trailing: 20))

                ForEach(months, id: \.start) { month in
                    Section {
                        ForEach(month.items) { expense in
                            Button { edit(expense) } label: {
                                DatedExpenseRow(expense: expense, showsVehicle: filteredVehicle == nil && vehicles.count > 1)
                                    .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            .swipeActions(edge: .trailing) {
                                Button("Delete", systemImage: "trash", role: .destructive) {
                                    context.delete(expense)
                                    try? context.save()
                                }
                            }
                        }
                    } header: {
                        HStack {
                            Text(month.start, format: .dateTime.month(.wide).year())
                            Spacer()
                            Text(Money.format(month.totals, fallback: Vehicle.localCurrencyCode))
                                .figure()
                                .textCase(nil)
                        }
                    }
                }
            }
            .listStyle(.plain)
            .overlay {
                if months.isEmpty {
                    ContentUnavailableView("No matching expenses", systemImage: "line.3.horizontal.decrease.circle",
                                           description: Text("Try another vehicle or category."))
                }
            }
        }
    }

    private var empty: some View {
        VStack(spacing: 18) {
            MascotBadge(size: 96)
            VStack(spacing: 6) {
                Text("No expenses yet").font(.title2.weight(.semibold))
                Text(vehicles.isEmpty
                     ? "Add your car in the Garage first."
                     : "Fuel, service, insurance — everything you pay for your car.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            if vehicles.isEmpty {
                Button("Go to Garage") { tab = .garage }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
            } else {
                Button("Add Expense", action: add)
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var filters: some View {
        HStack(spacing: 8) {
            if vehicles.count > 1 {
                Menu {
                    Picker("Vehicle", selection: $vehicleFilter) {
                        Text("All Vehicles").tag("")
                        ForEach(vehicles) { Text($0.displayName).tag($0.id.uuidString) }
                    }
                } label: {
                    FilterPill(title: filteredVehicle?.displayName ?? String(localized: "All Vehicles"),
                               isActive: filteredVehicle != nil)
                }
            }
            Menu {
                Picker("Category", selection: $category) {
                    Text("All Categories").tag(ExpenseCategory?.none)
                    ForEach(ExpenseCategory.allCases, id: \.self) { option in
                        Label { Text(option.title) } icon: { Image(systemName: option.systemImage) }
                            .tag(ExpenseCategory?.some(option))
                    }
                }
            } label: {
                FilterPill(title: category.map { String(localized: $0.title) } ?? String(localized: "Category"),
                           isActive: category != nil)
            }
            Spacer()
        }
    }

    // MARK: - Filtering

    /// The vehicle the list is narrowed to; nil for all, or when it is gone.
    private var filteredVehicle: Vehicle? {
        vehicles.first { $0.id.uuidString == vehicleFilter }
    }

    private var months: [SpendingMonth<Expense>] {
        let vehicleID = filteredVehicle?.id
        let shown = expenses.filter { expense in
            (vehicleID == nil || expense.vehicle?.id == vehicleID) && (category == nil || expense.category == category)
        }
        return Spending.months(shown) { $0.entry }
    }

    // MARK: - Actions

    private func add() {
        guard let vehicle = filteredVehicle ?? vehicles.selected(selectedVehicleID) else { return }
        sheet = vehicles.isLocked(vehicle, isPro: premium.isPro) ? .paywall : .add(vehicle)
    }

    private func edit(_ expense: Expense) {
        guard let vehicle = expense.vehicle else { return }
        sheet = vehicles.isLocked(vehicle, isPro: premium.isPro) ? .paywall : .edit(expense)
    }
}
