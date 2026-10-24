//
//  TripsView.swift
//  motlo
//
//  The selected car's journeys: on a map of the world at the top (full screen
//  behind it), the one under way first, then the rest a card
//  per year, newest first, with what the year's trips cost on the card's label
//  line. A trip opens in full. The + starts a new one; with more than one car,
//  the car button switches.
//

import SwiftData
import SwiftUI

struct TripsView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage("selectedVehicleID") private var selectedVehicleID = ""
    @State private var sheet: EditorSheet?

    var body: some View {
        NavigationStack {
            if let vehicle = vehicles.selected(selectedVehicleID) {
                TripList(vehicle: vehicle) { sheet = .trip(vehicle) }
                    .id(vehicle.id)
                    .navigationTitle("Trips")
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Add Trip", systemImage: "plus") { sheet = .trip(vehicle) }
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
                    .navigationTitle("Trips")
            }
        }
        .sheet(item: $sheet) { sheet in
            EditorSheetView(sheet: sheet) { selectedVehicleID = $0.id.uuidString }
        }
    }
}

private struct TripList: View {
    let vehicle: Vehicle
    let add: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let trips = vehicle.sortedTrips
        Group {
            if trips.isEmpty {
                ContentUnavailableView {
                    Label("No trips yet", systemImage: "location")
                } description: {
                    Text("Write down a journey: from where to where, when, and what it cost on the way.")
                } actions: {
                    Button("Add Trip", action: add)
                }
            } else {
                list(trips)
            }
        }
        .background(Color.canvas)
        .pushDestinations()
    }

    private func list(_ trips: [Trip]) -> some View {
        let underWay = trips.filter(\.isUnderWay)
        let years = Dictionary(grouping: trips.filter { !$0.isUnderWay }) {
            Calendar.current.component(.year, from: $0.startDate)
        }
        return ScrollView {
            VStack(spacing: 16) {
                let mapped = trips.filter(\.isOnMap)
                if !mapped.isEmpty {
                    mapCard(mapped)
                }
                if !underWay.isEmpty {
                    CardSection(title: "Under Way") {
                        Rows(underWay) { row($0) }
                    }
                }
                ForEach(years.keys.sorted(by: >), id: \.self) { year in
                    let yearTrips = years[year] ?? []
                    CardSection(title: Text(verbatim: String(year))) {
                        Text(verbatim: Money.format(yearTrips.flatMap { $0.records ?? [] }.totals,
                                                    fallback: vehicle.defaultCurrencyCode))
                            .foregroundStyle(Color.ink)
                            .figure()
                    } content: {
                        Rows(yearTrips) { row($0) }
                    }
                }
            }
            .padding(.top, 4)
            .padding(.bottom, 16)
        }
        .animation(reduceMotion ? nil : .default, value: trips.map(\.id))
    }

    /// The trips found on the map, still and small; the whole card opens it.
    private func mapCard(_ trips: [Trip]) -> some View {
        NavigationLink(value: Route.tripsMap(vehicle)) {
            TripsMap(trips: trips)
                .frame(height: 200)
                .allowsHitTesting(false)
                .clipShape(.rect(cornerRadius: 16, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.ink)
                        .frame(width: 30, height: 30)
                        .background(Color.surface, in: .circle)
                        .padding(10)
                }
                .padding(.horizontal, 16)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Map"))
        .accessibilityHint(Text("Shows your trips on the map"))
    }

    private func row(_ trip: Trip) -> some View {
        NavigationLink(value: trip) {
            TripRow(trip: trip)
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
