//
//  Timeline.swift
//  motloWidget
//
//  What the widgets show: every vehicle's due items from the shared store, most
//  urgent first. Refreshed after midnight, and by the app when it goes to the
//  background.
//

import MotloData
import MotloDomain
import SwiftData
import WidgetKit

nonisolated struct Upcoming: Identifiable, Sendable {
    let item: DueItem
    let vehicleName: String
    let unit: DistanceUnit
    /// To the item's date, estimated for distance; negative when past.
    let daysLeft: Int?

    var id: String { item.id }

    init(_ item: DueItem, vehicleName: String, unit: DistanceUnit, now: Date, calendar: Calendar = .current) {
        self.item = item
        self.vehicleName = vehicleName
        self.unit = unit
        daysLeft = item.effectiveDate.flatMap {
            calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: $0)).day
        }
    }
}

nonisolated struct DueEntry: TimelineEntry {
    let date: Date
    let upcoming: [Upcoming]
    let hasVehicles: Bool
    let isPro: Bool

    @MainActor
    static func load(now: Date = .now) -> DueEntry {
        let container = try? MotloStore.container()
        let vehicles = (try? container?.mainContext.fetch(FetchDescriptor<Vehicle>())) ?? []
        let upcoming = vehicles.flatMap { vehicle in
            vehicle.dueItems(now: now).map { Upcoming($0, vehicleName: vehicle.displayName, unit: vehicle.distanceUnit, now: now) }
        }
        return DueEntry(date: now, upcoming: upcoming.sorted(by: urgency), hasVehicles: !vehicles.isEmpty,
                        isPro: UserDefaults.shared.bool(forKey: "isPro"))
    }

    /// For the widget gallery.
    static var sample: DueEntry {
        let now = Date.now
        let day: TimeInterval = 86_400
        let records = [
            RecordSnapshot(kind: .insurance, coverage: .liability, date: now - 353 * day, nextDueDate: now + 12 * day),
            RecordSnapshot(kind: .inspection, date: now - 690 * day, nextDueDate: now + 40 * day),
            RecordSnapshot(kind: .maintenance, date: now - 300 * day, maintenanceItems: [.engineOil, .airFilter]),
            RecordSnapshot(kind: .tax, date: now - 100 * day, nextDueDate: now + 95 * day),
        ]
        let items = DueCalculator(distanceUnit: .kilometers).dueItems(vehicleID: UUID(), records: records, readings: [], now: now)
        let upcoming = items.map { Upcoming($0, vehicleName: "Fiat Egea", unit: .kilometers, now: now) }
        return DueEntry(date: now, upcoming: upcoming.sorted(by: urgency), hasVehicles: true, isPro: true)
    }

    private static func urgency(_ lhs: Upcoming, _ rhs: Upcoming) -> Bool {
        if lhs.item.status != rhs.item.status { return lhs.item.status < rhs.item.status }
        return (lhs.item.effectiveDate ?? .distantFuture) < (rhs.item.effectiveDate ?? .distantFuture)
    }
}

nonisolated struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> DueEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (DueEntry) -> Void) {
        let preview = context.isPreview
        Task { @MainActor in completion(preview ? .sample : .load()) }
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<DueEntry>) -> Void) {
        Task { @MainActor in
            let tomorrow = Calendar.current.startOfDay(for: .now.addingTimeInterval(86_400))
            completion(Timeline(entries: [.load()], policy: .after(tomorrow)))
        }
    }
}
