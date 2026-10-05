//
//  ExpensesView.swift
//  motlo
//
//  Everything spent on the selected vehicle, newest first, by month with each
//  month's total. Filtered by category, searchable by category or note; an
//  expense opens in full. With more than one car, the car button switches.
//

import SwiftData
import SwiftUI

struct ExpensesView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage("selectedVehicleID") private var selectedVehicleID = ""

    var body: some View {
        NavigationStack {
            if let vehicle = vehicles.selected(selectedVehicleID) {
                ExpenseHistory(vehicle: vehicle)
                    .id(vehicle.id)
                    .navigationTitle("Expenses")
                    .navigationBarTitleDisplayMode(.large)
                    .toolbar {
                        if vehicles.count > 1 {
                            ToolbarItem(placement: .topBarLeading) {
                                Menu {
                                    VehicleSwitcher(vehicles: vehicles, current: vehicle,
                                                    selectedVehicleID: $selectedVehicleID)
                                } label: {
                                    Label(vehicle.displayName, systemImage: "car")
                                }
                            }
                        }
                    }
            } else {
                ContentUnavailableView("No vehicle yet", systemImage: "car",
                                       description: Text("Add your car in the Garage first."))
                    .navigationTitle("Expenses")
            }
        }
    }
}

private struct ExpenseHistory: View {
    let vehicle: Vehicle

    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var expenses: [Expense]
    @State private var category: ExpenseCategory?
    @State private var search = ""

    init(vehicle: Vehicle) {
        self.vehicle = vehicle
        let id = vehicle.id
        _expenses = Query(filter: #Predicate<Expense> { $0.vehicle?.id == id },
                          sort: [SortDescriptor(\.date, order: .reverse), SortDescriptor(\.createdAt, order: .reverse)])
    }

    var body: some View {
        Group {
            if expenses.isEmpty {
                ContentUnavailableView {
                    Label("No expenses yet", systemImage: "list.bullet.rectangle")
                } description: {
                    Text("Expenses you add appear here.")
                }
            } else {
                list
            }
        }
        .toolbar {
            if !expenses.isEmpty {
                ToolbarItem(placement: .topBarTrailing) { filterMenu }
            }
        }
        .navigationDestination(for: Expense.self) { ExpenseDetail(expense: $0) }
    }

    private var list: some View {
        List {
            ForEach(filtered.grouped(by: .month), id: \.start) { month in
                Section {
                    ForEach(month.expenses) { expense in
                        NavigationLink(value: expense) { ExpenseRow(expense: expense) }
                            .listRowInsets(EdgeInsets(top: 7, leading: 16, bottom: 7, trailing: 16))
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
                        Text(verbatim: Money.format(month.totals, fallback: vehicle.currencyCode)).figure()
                    }
                    .font(.subheadline.weight(.semibold))
                }
            }
        }
        .listSectionSpacing(.compact)
        .environment(\.defaultMinListRowHeight, 44)
        .animation(reduceMotion ? nil : .default, value: filtered.map(\.id))
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Search expenses"))
        .overlay {
            if filtered.isEmpty {
                if search.isEmpty {
                    ContentUnavailableView("Nothing here", systemImage: "line.3.horizontal.decrease.circle",
                                           description: Text("No expenses of this kind yet."))
                } else {
                    ContentUnavailableView.search(text: search)
                }
            }
        }
    }

    private var filterMenu: some View {
        Menu {
            Picker("Filter", selection: $category) {
                Label("All", systemImage: "line.3.horizontal.decrease").tag(ExpenseCategory?.none)
                ForEach(ExpenseCategory.allCases, id: \.self) { option in
                    Label { Text(option.title) } icon: { Image(systemName: option.systemImage) }
                        .tag(ExpenseCategory?.some(option))
                }
            }
        } label: {
            Label("Filter", systemImage: category == nil
                  ? "line.3.horizontal.decrease.circle"
                  : "line.3.horizontal.decrease.circle.fill")
        }
    }

    private var filtered: [Expense] {
        expenses.filter { expense in
            guard category == nil || expense.category == category else { return false }
            guard !search.isEmpty else { return true }
            return [String(localized: expense.category.title), expense.notes ?? ""]
                .contains { $0.localizedCaseInsensitiveContains(search) }
        }
    }
}
