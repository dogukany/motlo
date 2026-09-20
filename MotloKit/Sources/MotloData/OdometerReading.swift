//
//  OdometerReading.swift
//  MotloData
//
//  One mileage entry, in kilometres. The only place a mileage is stored: a
//  record with a mileage owns one of these rather than keeping its own copy.
//

import Foundation
import SwiftData

@Model
public final class OdometerReading {
    public var id: UUID = UUID()
    public var date: Date = Date.now
    public var value: Int = 0

    public var vehicle: Vehicle?
    /// Set when the reading came in with a record rather than on its own.
    public var record: VehicleRecord?

    public init(value: Int, date: Date = .now, vehicle: Vehicle? = nil) {
        self.id = UUID()
        self.value = value
        self.date = date
        self.vehicle = vehicle
    }
}
