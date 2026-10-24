//
//  OdometerEntry.swift
//  motlo
//
//  A reading written down on its own, without an expense. As the owner typed
//  it, in the vehicle's unit; nothing is converted.
//

import Foundation
import SwiftData

@Model
final class OdometerEntry {
    var id: UUID = UUID()
    var date: Date = Date.now
    /// Above zero, in the vehicle's `distanceUnit`.
    var value: Int = 0
    var createdAt: Date = Date.now

    // The inverse is declared on `Vehicle.odometerEntries`.
    @Relationship(deleteRule: .nullify)
    var vehicle: Vehicle?

    init(value: Int, date: Date = .now, vehicle: Vehicle) {
        self.id = UUID()
        self.value = value
        self.date = date
        self.vehicle = vehicle
        self.createdAt = .now
    }
}
