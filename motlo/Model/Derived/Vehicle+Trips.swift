//
//  Vehicle+Trips.swift
//  motlo
//
//  A car's trips, newest first, and the one under way.
//

import Foundation

extension Vehicle {
    /// Newest first.
    var sortedTrips: [Trip] {
        (trips ?? []).sorted { ($0.startDate, $0.createdAt) > ($1.startDate, $1.createdAt) }
    }

    /// The trip under way. There is at most one (`DomainRules`).
    var tripUnderWay: Trip? {
        sortedTrips.first { $0.isUnderWay }
    }
}
