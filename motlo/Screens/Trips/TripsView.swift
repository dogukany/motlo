import CoreLocation
import SwiftData
import SwiftUI

/// The Trips tab: the trip under way on top, then every trip month by month,
/// each with its route drawn small and what was spent on it.
struct TripsView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage(PreferenceKey.selectedVehicleID) private var selectedVehicleID = ""
    @Environment(AppRouter.self) private var router

    var body: some View {
        NavigationStack {
            if let vehicle = vehicles.selected(selectedVehicleID) {
                TripList(vehicle: vehicle)
                    .id(vehicle.id)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) { addMenu(vehicle) }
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
                           detail: "Add your car, then the trips you make with it.") {
                    Button("Add Vehicle") { router.sheet = .vehicle(nil) }.emptyStateAction()
                }
            }
        }
    }

    /// Only trips, as each list's + adds only its own kind.
    private func addMenu(_ vehicle: Vehicle) -> some View {
        Menu {
            if vehicle.tripUnderWay == nil {
                Button("Start Trip", systemImage: "location.fill") { router.sheet = .startingTrip(vehicle) }
            }
            Button("Past Trip", systemImage: "calendar") { router.sheet = .pastTrip(vehicle) }
        } label: {
            Label("Add", systemImage: "plus")
        }
    }
}

private struct TripList: View {
    let vehicle: Vehicle

    @Environment(AppRouter.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let trips = vehicle.sortedTrips
        Group {
            if trips.isEmpty {
                EmptyState(title: "No trips yet", systemImage: "map",
                           detail: "Start one as you set off: motlo records the route and adds up what it costs.") {
                    Button("Start Trip") { router.sheet = .startingTrip(vehicle) }.emptyStateAction()
                }
            } else {
                list(trips)
            }
        }
        .background(Color.canvas)
        .navigationTitle(trips.isEmpty ? Text(verbatim: "") : Text("Trips"))
        .navigationBarTitleDisplayMode(trips.isEmpty ? .inline : .large)
        .pushDestinations()
    }

    private func list(_ trips: [Trip]) -> some View {
        let calendar = Calendar.current
        let months = Dictionary(grouping: trips.filter { !$0.isUnderWay }) {
            calendar.dateInterval(of: .month, for: $0.startedAt)?.start ?? $0.startedAt
        }
        .sorted { $0.key > $1.key }
        return ScrollView {
            VStack(spacing: 16) {
                if let trip = vehicle.tripUnderWay { UnderWayCard(trip: trip) }
                ForEach(months, id: \.key) { start, trips in
                    CardSection(title: monthTitle(start)) {
                        EmptyView()
                    } content: {
                        Rows(trips) { TripLink(trip: $0) }
                    }
                }
            }
            .padding(.top, 4)
            .padding(.bottom, 16)
        }
        .animation(reduceMotion ? nil : .default, value: trips.map(\.id))
    }

    /// "October", or "October 2025" before this year.
    private func monthTitle(_ start: Date) -> Text {
        let thisYear = Calendar.current.isDate(start, equalTo: .now, toGranularity: .year)
        return Text(start, format: thisYear ? .dateTime.month(.wide) : .dateTime.month(.wide).year())
    }
}

/// The trip under way, in the entry sheets' tinted card: where to, how long,
/// the route so far and the distance; the card opens the live screen.
private struct UnderWayCard: View {
    let trip: Trip

    @Environment(TripTracker.self) private var tracker
    @Environment(AppRouter.self) private var router

    var body: some View {
        Button { router.cover = .liveTrip(trip) } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label(trip.displayTitle, systemImage: "location.fill")
                    Spacer(minLength: 8)
                    Text(trip.startedAt, style: .timer).monospacedDigit()
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.numberMuted)
                .lineLimit(1)
                TripMap(coordinates: tracker.trip?.id == trip.id ? tracker.coordinates : trip.coordinates, isLive: true)
                    .frame(height: 120)
                    .clipShape(.rect(cornerRadius: 12, style: .continuous))
                    .allowsHitTesting(false)
                Text(verbatim: (trip.vehicle?.distanceUnit ?? .kilometers).format(distance: trip.distance))
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(Color.numberInk)
                    .figure()
                    .contentTransition(.numericText())
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .overlay(alignment: .bottomTrailing) {
            Button("End") { router.sheet = .endingTrip(trip) }
                .buttonStyle(.borderedProminent)
                .tint(Color.brand)
        }
        .padding(16)
        .background(Color.numberTint, in: .rect(cornerRadius: 16, style: .continuous))
        .padding(.horizontal, 16)
    }
}

private struct TripLink: View {
    let trip: Trip

    @Environment(\.currency) private var currency
    @State private var deleting: Trip?

    var body: some View {
        NavigationLink(value: trip) {
            HStack(spacing: 12) {
                RouteThumbnail(coordinates: trip.coordinates)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: trip.displayTitle).font(.subheadline.weight(.semibold))
                    Text(verbatim: [trip.dates, (trip.vehicle?.distanceUnit ?? .kilometers).format(distance: trip.distance)]
                        .joined(separator: " · "))
                        .font(.footnote)
                        .foregroundStyle(Color.inkMuted)
                }
                Spacer(minLength: 8)
                if trip.spent > 0 {
                    Text(verbatim: Money.format(trip.spent, currency: currency))
                        .font(.subheadline.weight(.semibold))
                        .figure()
                }
            }
            .lineLimit(1)
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Delete", systemImage: "trash", role: .destructive) { deleting = trip }
        }
        .confirmsDelete($deleting)
    }
}

/// The route itself in the row's tile, where other rows show their kind; a
/// trip written down afterwards has no route and shows a map.
private struct RouteThumbnail: View {
    let coordinates: [CLLocationCoordinate2D]

    @ScaledMetric(relativeTo: .body) private var size = 36.0

    var body: some View {
        if coordinates.count > 1 {
            RouteShape(coordinates: coordinates)
                .stroke(Color.brand, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                .padding(size * 0.22)
                .frame(width: size, height: size)
                .background(Color.tile, in: .rect(cornerRadius: size * 0.25, style: .continuous))
                .accessibilityHidden(true)
        } else {
            RowIcon(systemName: "map")
        }
    }
}

/// The route fitted to the rect, its proportions kept (longitude narrows away
/// from the equator).
nonisolated private struct RouteShape: Shape {
    let coordinates: [CLLocationCoordinate2D]

    func path(in rect: CGRect) -> Path {
        let lats = coordinates.map(\.latitude)
        let lons = coordinates.map(\.longitude)
        guard let south = lats.min(), let north = lats.max(), let west = lons.min(), let east = lons.max() else {
            return Path()
        }
        let narrowing = cos((south + north) / 2 * .pi / 180)
        let width = (east - west) * narrowing
        let height = north - south
        let scale = min(rect.width, rect.height) / max(width, height, .ulpOfOne)
        let left = rect.minX + (rect.width - width * scale) / 2
        let top = rect.minY + (rect.height - height * scale) / 2
        // A few hundred points draw the same line at this size.
        let step = max(1, coordinates.count / 200)
        let points = stride(from: 0, to: coordinates.count, by: step).map { index in
            CGPoint(x: left + (coordinates[index].longitude - west) * narrowing * scale,
                    y: top + (north - coordinates[index].latitude) * scale)
        }
        return Path { $0.addLines(points) }
    }
}
