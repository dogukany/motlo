//
//  TripsMap.swift
//  motlo
//
//  Every trip of the car on one map, as far as the world goes: a line from
//  where each started to where it went, along the curve of the earth, a dot at
//  the start and a flag at the end. Small and still at the top of Trips; full
//  screen behind it, where a flag opens its trip.
//

import MapKit
import SwiftUI

struct TripsMap: View {
    let trips: [Trip]
    var selection: Binding<UUID?>?

    var body: some View {
        Group {
            if let selection {
                Map(initialPosition: .automatic, selection: selection) { content }
            } else {
                Map(initialPosition: .automatic, interactionModes: []) { content }
            }
        }
        .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
    }

    @MapContentBuilder
    private var content: some MapContent {
        ForEach(trips) { trip in
            if let start = trip.originCoordinate, let end = trip.destinationCoordinate {
                MapPolyline(coordinates: [start, end], contourStyle: .geodesic)
                    .stroke(Color.brand, style: StrokeStyle(lineWidth: 3, lineCap: .round,
                                                            dash: trip.isUnderWay ? [6, 5] : []))
            }
            if let start = trip.originCoordinate {
                Annotation(trip.origin, coordinate: start) {
                    Circle()
                        .fill(Color.brand)
                        .stroke(.white, lineWidth: 2)
                        .frame(width: 10, height: 10)
                }
                .annotationTitles(.hidden)
            }
            if let end = trip.destinationCoordinate {
                Marker(trip.title, systemImage: "flag.fill", coordinate: end)
                    .tint(Color.brand)
                    .tag(trip.id)
                    // The small map is a picture; names only full screen.
                    .annotationTitles(selection == nil ? .hidden : .automatic)
            }
        }
    }
}

/// The map full screen. A flag opens its trip.
struct TripsMapScreen: View {
    let trips: [Trip]

    @State private var selection: UUID?
    @State private var opened: Trip?

    var body: some View {
        TripsMap(trips: trips, selection: $selection)
            .ignoresSafeArea(edges: .bottom)
            .navigationTitle("Map")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: selection) {
                guard let selection else { return }
                opened = trips.first { $0.id == selection }
                self.selection = nil
            }
            .navigationDestination(item: $opened) { TripDetail(trip: $0) }
    }
}
