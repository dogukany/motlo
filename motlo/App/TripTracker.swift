import CoreLocation
import Foundation
import Observation
import SwiftData

/// Records the trip under way on this iPhone: its route and distance from GPS,
/// with the screen off too. "While Using" is enough: a background activity
/// session keeps updates coming and shows iOS's blue location pill. What was
/// recorded is saved every half minute, so a trip cut short by the system
/// picks up at the next launch.
@MainActor @Observable
final class TripTracker {
    /// The route so far, for the live map; the trip's own copy lags by up to `saveEvery`.
    private(set) var coordinates: [CLLocationCoordinate2D] = []
    /// Now, in the vehicle's unit per hour; nil until GPS knows.
    private(set) var speed: Double?
    /// Location is off for motlo or for the whole phone.
    private(set) var isDenied = false
    private(set) var trip: Trip?

    @ObservationIgnored private var context: ModelContext?
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var serviceSession: CLServiceSession?
    @ObservationIgnored private var backgroundSession: CLBackgroundActivitySession?
    @ObservationIgnored private var last: CLLocation?
    @ObservationIgnored private var savedAt = Date.distantPast

    private static let saveEvery: TimeInterval = 30
    /// Worse fixes come from tunnels and buildings and would add distance never driven.
    private static let worstAccuracy: CLLocationAccuracy = 50
    /// Standing still, GPS wanders a few metres.
    private static let shortestStep: CLLocationDistance = 15
    /// Longer than this between two points, the car was standing, not driving.
    private static let longestGap: TimeInterval = 120
    /// A speed GPS is less sure of than this (m/s) can spike the top speed.
    private static let worstSpeedAccuracy: CLLocationSpeedAccuracy = 3

    /// Started from the Start sheet, so the session begins in the foreground as iOS requires.
    func record(_ trip: Trip, in context: ModelContext) {
        guard self.trip?.id != trip.id else { return }
        stop()
        self.trip = trip
        self.context = context
        coordinates = trip.coordinates
        last = coordinates.last.map { CLLocation(latitude: $0.latitude, longitude: $0.longitude) }
        UserDefaults.standard.set(trip.id.uuidString, forKey: PreferenceKey.recordedTripID)
        serviceSession = CLServiceSession(authorization: .whenInUse)
        backgroundSession = CLBackgroundActivitySession()
        task = Task { [weak self] in
            do {
                for try await update in CLLocationUpdate.liveUpdates(.automotiveNavigation) {
                    guard let self else { return }
                    isDenied = update.authorizationDenied || update.authorizationDeniedGlobally
                    if let location = update.location { add(location) }
                }
            } catch {
                // The stream ends only when the task is cancelled.
            }
        }
    }

    /// At launch: the trip this iPhone was recording, if it is still under
    /// way. A trip started on another iPhone syncs here but isn't recorded twice.
    func resume(from tripsUnderWay: [Trip], in context: ModelContext) {
        guard trip == nil,
              let id = UserDefaults.standard.string(forKey: PreferenceKey.recordedTripID),
              let trip = tripsUnderWay.first(where: { $0.id.uuidString == id })
        else { return }
        record(trip, in: context)
    }

    /// Writes the route to the trip and names where it ended; ending it is the caller's.
    func stop() {
        if let trip, let context, let last { name(trip, end: true, at: last, in: context) }
        task?.cancel()
        task = nil
        backgroundSession?.invalidate()
        backgroundSession = nil
        serviceSession?.invalidate()
        serviceSession = nil
        save()
        trip = nil
        context = nil
        last = nil
        speed = nil
        coordinates = []
        UserDefaults.standard.removeObject(forKey: PreferenceKey.recordedTripID)
    }

    private func add(_ location: CLLocation) {
        guard let trip, let context, location.horizontalAccuracy >= 0,
              location.horizontalAccuracy <= Self.worstAccuracy else { return }
        let unit = trip.vehicle?.distanceUnit ?? .kilometers
        if location.speed >= 0, location.speedAccuracy >= 0, location.speedAccuracy <= Self.worstSpeedAccuracy {
            let now = unit.perHour(location.speed)
            speed = now
            trip.topSpeed = max(trip.topSpeed, now)
        }
        if let last {
            let step = location.distance(from: last)
            guard step >= Self.shortestStep else { return }
            trip.distance += step / unit.meters
            let gap = location.timestamp.timeIntervalSince(last.timestamp)
            if gap <= Self.longestGap { trip.drivingTime += gap }
        } else if trip.startPlace == nil {
            name(trip, end: false, at: location, in: context)
        }
        last = location
        coordinates.append(location.coordinate)
        if Date.now.timeIntervalSince(savedAt) >= Self.saveEvery { save() }
    }

    /// The district or town, as people say where they set off from.
    private func name(_ trip: Trip, end: Bool, at location: CLLocation, in context: ModelContext) {
        Task {
            guard let placemark = try? await CLGeocoder().reverseGeocodeLocation(location).first,
                  let place = placemark.subLocality ?? placemark.locality else { return }
            if end { trip.endPlace = place } else { trip.startPlace = place }
            do {
                try context.save()
            } catch {
                // Kept in memory; written with the next save.
            }
        }
    }

    private func save() {
        guard let trip, let context, !coordinates.isEmpty else { return }
        trip.route = TripRoute.pack(coordinates)
        savedAt = .now
        do {
            try context.save()
        } catch {
            // Still in memory: written again with the next save.
        }
    }
}
