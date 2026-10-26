import SwiftData
import SwiftUI

struct RecordsView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage(PreferenceKey.selectedVehicleID) private var selectedVehicleID = ""
    @Environment(AppRouter.self) private var router

    var body: some View {
        NavigationStack {
            if let vehicle = vehicles.selected(selectedVehicleID) {
                RecordHistory(vehicle: vehicle)
                    .id(vehicle.id)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            AddMenu(vehicle: vehicle) { Label("Add", systemImage: "plus") }
                        }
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
                EmptyState(title: "No vehicle yet", systemImage: "car",
                           detail: "Add your car, then what you pay and do for it.") {
                    Button("Add Vehicle") { router.sheet = .vehicle(nil) }.emptyStateAction()
                }
            }
        }
    }
}

private struct RecordHistory: View {
    let vehicle: Vehicle

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.currency) private var currency
    @Environment(AppRouter.self) private var router
    /// Nil shows every kind.
    @State private var filter: RecordKind?

    var body: some View {
        let records = vehicle.sortedRecords
        Group {
            if records.isEmpty {
                EmptyState(title: "Nothing written down yet", systemImage: "doc.text",
                           detail: "What you pay, what's done for the car and its odometer readings appear here.") {
                    Button("Add Expense") { router.sheet = .expense(vehicle) }.emptyStateAction()
                }
            } else {
                history(records)
            }
        }
        .background(Color.canvas)
        // A title over a list; with nothing to list, the empty screen says it
        // alone and sits where the Garage's does.
        .navigationTitle(records.isEmpty ? Text(verbatim: "") : Text("Records"))
        .navigationBarTitleDisplayMode(records.isEmpty ? .inline : .large)
        .pushDestinations()
    }

    private func history(_ records: [VehicleRecord]) -> some View {
        let shown = filter.map { kind in records.filter { $0.kind == kind } } ?? records
        return ScrollView {
            VStack(spacing: 16) {
                chips(records)
                LazyVStack(spacing: 16) {
                    ForEach(shown.byMonth(), id: \.start) { month in
                        CardSection(title: monthTitle(month.start)) {
                            if let total = month.total {
                                Text(verbatim: Money.format(total, currency: currency))
                                    .foregroundStyle(Color.ink)
                                    .figure()
                            }
                        } content: {
                            Rows(month.records) { RecordLink(record: $0) }
                        }
                    }
                }
            }
            .padding(.top, 4)
            .padding(.bottom, 16)
        }
        .animation(reduceMotion ? nil : .default, value: shown.map(\.id))
        // The last of the chosen kind deleted: back to all of them.
        .onChange(of: shown.isEmpty) { _, isEmpty in
            if isEmpty { filter = nil }
        }
    }

    /// "October", or "October 2025" before this year.
    private func monthTitle(_ start: Date) -> Text {
        let thisYear = Calendar.current.isDate(start, equalTo: .now, toGranularity: .year)
        return Text(start, format: thisYear ? .dateTime.month(.wide) : .dateTime.month(.wide).year())
    }

    private func chips(_ records: [VehicleRecord]) -> some View {
        let present = Set(records.map(\.kind))
        let kinds = RecordKind.allCases.filter(present.contains)
        return ScrollView(.horizontal) {
            HStack(spacing: 6) {
                chip(nil, title: Text("All"))
                ForEach(kinds, id: \.self) { chip($0, title: Text($0.title)) }
            }
        }
        .contentMargins(.horizontal, 16, for: .scrollContent)
        .scrollIndicators(.hidden)
    }

    private func chip(_ option: RecordKind?, title: Text) -> some View {
        Chip(title: title, isSelected: filter == option) {
            withAnimation(reduceMotion ? nil : .snappy) { filter = option }
        }
    }
}

private struct RecordMonth {
    let start: Date
    let records: [VehicleRecord]

    /// Nil when nothing in the month has a cost, so readings alone don't read as free.
    var total: Int? {
        records.contains { $0.amount != nil } ? records.total : nil
    }
}

private extension Array where Element == VehicleRecord {
    /// Records already newest first, gathered into months in that order.
    func byMonth(calendar: Calendar = .current) -> [RecordMonth] {
        var months: [(start: Date, records: [VehicleRecord])] = []
        for record in self {
            let start = calendar.dateInterval(of: .month, for: record.date)?.start ?? record.date
            if let last = months.indices.last, months[last].start == start {
                months[last].records.append(record)
            } else {
                months.append((start, [record]))
            }
        }
        return months.map { RecordMonth(start: $0.start, records: $0.records) }
    }
}
