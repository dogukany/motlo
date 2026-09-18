//
//  Country.swift
//  MotloDomain
//
//  What a vehicle's country decides: its currency and distance unit, both taken
//  from the region. There are no per-country calendars; due dates come from the
//  owner's own records, so every country works the same way.
//

import Foundation

public struct Country: Sendable {
    public var code: String
    public var currencyCode: String
    public var distanceUnit: DistanceUnit
    /// Code in the blue band on the left of the plate; only Turkish plates are drawn with one.
    public var plateBandCode: String?

    public init(code: String) {
        let code = code.uppercased()
        let region = Locale(identifier: "und_\(code)")
        self.code = code
        self.currencyCode = region.currency?.identifier ?? "EUR"
        self.distanceUnit = region.measurementSystem == .metric ? .kilometers : .miles
        self.plateBandCode = code == "TR" ? "TR" : nil
    }
}
