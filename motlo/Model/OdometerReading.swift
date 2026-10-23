//
//  OdometerReading.swift
//  motlo
//
//  A reading written down on its own, without an expense. As the owner typed
//  it, in kilometres or miles, whichever their region uses; nothing is converted.
//

import Foundation
import SwiftData

@Model
final class OdometerReading {
    var id: UUID = UUID()
    var date: Date = Date.now
    var value: Int = 0
    var createdAt: Date = Date.now

    var vehicle: Vehicle?

    init(value: Int, date: Date = .now, vehicle: Vehicle? = nil) {
        self.id = UUID()
        self.value = value
        self.date = date
        self.vehicle = vehicle
        self.createdAt = .now
    }
}
