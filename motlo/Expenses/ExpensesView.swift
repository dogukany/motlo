//
//  ExpensesView.swift
//  motlo
//
//  Everything spent on the selected vehicle, newest first, by month with each
//  month's total on the same edge as the amounts. Searchable by category or
//  note, and filtered by the category chips under the search bar, which show
//  only the kinds this car has; an expense opens in full. With more than one
//  car, the car button switches.
//

import SwiftData
import SwiftUI

struct ExpensesView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage("selectedVehicleID") private var selectedVehicleID = ""
    @State private var path: [Expense] = []

    var body: some View {
        NavigationStack(path: $path) {
            if let vehicle = vehicles.selected(selectedVehicleID) {
                ExpenseHistory(vehicle: vehicle, path: $path)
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
    @Binding var path: [Expense]

    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var expenses: [Expense]
    @State private var category: ExpenseCategory?
    @State private var search = ""

    init(vehicle: Vehicle, path: Binding<[Expense]>) {
        self.vehicle = vehicle
        _path = path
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
        .navigationDestination(for: Expense.self) { ExpenseDetail(expense: $0) }
    }

    private var list: some View {
        List {
            ForEach(filtered.grouped(by: .month), id: \.start) { month in
                Section {
                    ForEach(month.expenses) { expense in
                        // A button rather than a link: no chevron pushing the amount off the edge.
                        Button { path.append(expense) } label: { ExpenseRow(expense: expense) }
                            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                            .swipeActions(edge: .trailing) {
                                Button("Delete", systemImage: "trash", role: .destructive) {
                                    context.delete(expense)
                                    try? context.save()
                                }
                            }
                    }
                } header: {
                    HStack(alignment: .firstTextBaseline) {
                        Text(month.start, format: Calendar.current.isDate(month.start, equalTo: .now, toGranularity: .year)
                             ? .dateTime.month(.wide) : .dateTime.month(.wide).year())
                        Spacer()
                        Text(verbatim: Money.format(month.totals, fallback: vehicle.currencyCode)).figure()
                    }
                    .font(.headline)
                    .foregroundStyle(Color.primary)
                    .textCase(nil)
                }
            }
        }
        .listSectionSpacing(.compact)
        .environment(\.defaultMinListRowHeight, 44)
        .animation(reduceMotion ? nil : .default, value: filtered.map(\.id))
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Search expenses"))
        .safeAreaInset(edge: .top, spacing: 0) { chips }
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

    /// All, then each kind this car has, in the categories' own order. The
    /// chosen one stays even once nothing of its kind is left, so it can be cleared.
    private var chips: some View {
        let present = Set(expenses.map(\.category))
        let options = ExpenseCategory.allCases.filter { present.contains($0) || $0 == category }
        return ScrollView(.horizontal) {
            HStack(spacing: 6) {
                chip(nil)
                ForEach(options, id: \.self) { chip($0) }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .scrollIndicators(.hidden)
        .background(Color(.systemGroupedBackground))
    }

    private func chip(_ option: ExpenseCategory?) -> some View {
        Button {
            withAnimation(reduceMotion ? nil : .snappy) { category = option }
        } label: {
            EntryChip(title: option.map { Text($0.title) } ?? Text("All"),
                      style: category == option ? .selected : .plain)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(category == option ? .isSelected : [])
    }

    private var filtered: [Expense] {
        expenses.filter { expense in
            guard category == nil || expense.category == category else { return false }
            guard !search.isEmpty else { return true }
            return [String(localized: expense.category.title), expense.notes ?? "", expense.policy?.title ?? ""]
                .contains { $0.localizedCaseInsensitiveContains(search) }
        }
    }
}
