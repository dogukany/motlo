//
//  ExpensesView.swift
//  motlo
//
//  Everything written down for the selected vehicle, newest first: its
//  expenses and its odometer readings, a card for each month with what was
//  spent in it (readings cost nothing) on its label line, filtered by the
//  chips at the top: the readings, and only the kinds of expense this car has.
//  An expense opens in full; a record is deleted from its context menu. With
//  more than one car, the car button switches.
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
                    .navigationTitle("Records")
                    .navigationBarTitleDisplayMode(.large)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            AddMenu(vehicle: vehicle) { Label("Add", systemImage: "plus") }
                        }
                        if vehicles.count > 1 {
                            ToolbarItem(placement: .topBarLeading) {
                                VehicleMenu(vehicles: vehicles, current: vehicle, selectedVehicleID: $selectedVehicleID)
                            }
                        }
                    }
            } else {
                ContentUnavailableView("No vehicle yet", systemImage: "car",
                                       description: Text("Add your car in the Garage first."))
                    .navigationTitle("Records")
            }
        }
    }
}

private struct ExpenseHistory: View {
    let vehicle: Vehicle

    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var expenses: [Expense]
    @Query private var readings: [OdometerEntry]
    @State private var filter = Filter.all
    @State private var failure: PersistenceFailure?

    /// What the chips narrow the list to.
    private enum Filter: Hashable {
        case all, readings
        case category(ExpenseCategory)
    }

    init(vehicle: Vehicle) {
        self.vehicle = vehicle
        let id = vehicle.id
        _expenses = Query(filter: #Predicate<Expense> { $0.vehicle?.id == id })
        _readings = Query(filter: #Predicate<OdometerEntry> { $0.vehicle?.id == id })
    }

    var body: some View {
        Group {
            if expenses.isEmpty && readings.isEmpty {
                ContentUnavailableView {
                    Label("Nothing written down yet", systemImage: "list.bullet.rectangle")
                } description: {
                    Text("Expenses and odometer readings you add appear here.")
                }
            } else {
                history
            }
        }
        .background(Color.canvas)
        .persistenceAlert($failure)
        .navigationDestination(for: Expense.self) { ExpenseDetail(expense: $0) }
    }

    /// The chips, then a card for each month: its name and what it cost on the
    /// card's label line, its records under it, as the Garage shows its own.
    private var history: some View {
        let records = filtered
        return ScrollView {
            VStack(spacing: 16) {
                chips
                LazyVStack(spacing: 16) {
                    ForEach(records.byMonth(), id: \.start) { month in
                        CardSection(title: monthTitle(month.start)) {
                            Text(verbatim: Money.format(month.totals, fallback: vehicle.defaultCurrencyCode))
                                .foregroundStyle(Color.ink)
                                .figure()
                        } content: {
                            Rows(month.records) { row($0) }
                        }
                    }
                }
            }
            .padding(.top, 4)
            .padding(.bottom, 16)
        }
        .animation(reduceMotion ? nil : .default, value: records.map(\.id))
        .overlay {
            if records.isEmpty {
                ContentUnavailableView("Nothing here", systemImage: "line.3.horizontal.decrease.circle",
                                       description: Text("Nothing of this kind yet."))
            }
        }
    }

    /// "October", or "October 2025" before this year.
    private func monthTitle(_ start: Date) -> Text {
        let thisYear = Calendar.current.isDate(start, equalTo: .now, toGranularity: .year)
        return Text(start, format: thisYear ? .dateTime.month(.wide) : .dateTime.month(.wide).year())
    }

    @ViewBuilder
    private func row(_ record: RecentRecord) -> some View {
        switch record {
        case let .expense(expense):
            NavigationLink(value: expense) {
                ExpenseRow(expense: expense)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .contextMenu { deleteButton(record) }
        case let .reading(reading):
            ReadingRow(reading: reading)
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
                .contentShape(.rect)
                .contextMenu { deleteButton(record) }
        }
    }

    private func deleteButton(_ record: RecentRecord) -> some View {
        Button("Delete", systemImage: "trash", role: .destructive) {
            do {
                switch record {
                case let .expense(expense): try context.deleteAndSave(expense)
                case let .reading(reading): try context.deleteAndSave(reading)
                }
            } catch {
                failure = PersistenceFailure(error, action: .delete)
            }
        }
    }

    /// All, the readings when there are any, then each kind of expense this car
    /// has, in the categories' own order. The chosen one stays even once nothing
    /// of its kind is left, so it can be cleared.
    private var chips: some View {
        let present = Set(expenses.map(\.category))
        let categories = ExpenseCategory.allCases.filter { present.contains($0) || filter == .category($0) }
        return ScrollView(.horizontal) {
            HStack(spacing: 6) {
                chip(.all, title: Text("All"))
                if !readings.isEmpty || filter == .readings {
                    chip(.readings, title: Text("Odometer"))
                }
                ForEach(categories, id: \.self) { chip(.category($0), title: Text($0.title)) }
            }
        }
        .contentMargins(.horizontal, 16, for: .scrollContent)
        .scrollIndicators(.hidden)
    }

    private func chip(_ option: Filter, title: Text) -> some View {
        Button {
            withAnimation(reduceMotion ? nil : .snappy) { filter = option }
        } label: {
            EntryChip(title: title, style: filter == option ? .selected : .plain)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(filter == option ? .isSelected : [])
    }

    private var filtered: [RecentRecord] {
        let shownExpenses: [Expense] = switch filter {
        case .all: expenses
        case .readings: []
        case let .category(category): expenses.filter { $0.category == category }
        }
        let shownReadings = filter == .all || filter == .readings ? readings : []
        return RecentRecord.newestFirst(shownExpenses, shownReadings)
    }
}
