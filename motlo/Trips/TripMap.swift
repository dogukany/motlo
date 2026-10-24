//
//  TripMap.swift
//  motlo
//
//  A trip on the map: where it started and where it went, and the road
//  between them as Apple Maps would drive it; a great-circle line when there
//  is no road to find, such as across a sea or with no connection.
//

import MapKit
import SwiftUI

struct TripMap: View {
    let trip: Trip

    @State private var route: MKRoute?

    var body: some View {
        Map(initialPosition: .automatic, interactionModes: [.zoom, .pan]) {
            if let start = trip.originCoordinate {
                Marker(trip.origin, systemImage: "circle.fill", coordinate: start)
                    .tint(Color.ink)
            }
            if let end = trip.destinationCoordinate {
                Marker(trip.destination, systemImage: "flag.fill", coordinate: end)
                    .tint(Color.brand)
            }
            if let route {
                MapPolyline(route)
                    .stroke(Color.brand, lineWidth: 4)
            } else if let start = trip.originCoordinate, let end = trip.destinationCoordinate {
                MapPolyline(coordinates: [start, end], contourStyle: .geodesic)
                    .stroke(Color.brand.opacity(0.6), style: StrokeStyle(lineWidth: 3, dash: [6, 5]))
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .task(id: trip.routeKey) { await findRoute() }
    }

    private func findRoute() async {
        guard let start = trip.originCoordinate, let end = trip.destinationCoordinate else {
            route = nil
            return
        }
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: start))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: end))
        request.transportType = .automobile
        let response = try? await MKDirections(request: request).calculate()
        route = response?.routes.first
    }
}

extension Trip {
    var originCoordinate: CLLocationCoordinate2D? {
        guard let latitude = originLatitude, let longitude = originLongitude else { return nil }
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var destinationCoordinate: CLLocationCoordinate2D? {
        guard let latitude = destinationLatitude, let longitude = destinationLongitude else { return nil }
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    /// Whether there is anything to put on the map.
    var isOnMap: Bool { originCoordinate != nil || destinationCoordinate != nil }

    /// Changes when either end moves, so the road is looked up again.
    var routeKey: [Double?] { [originLatitude, originLongitude, destinationLatitude, destinationLongitude] }
}
