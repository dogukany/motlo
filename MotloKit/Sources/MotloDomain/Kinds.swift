//
//  Kinds.swift
//  MotloDomain
//
//  What motlo tracks. The concepts are English; local names such as "MTV" or
//  "Kasko" are their translations, resolved in the app's String Catalog.
//

import Foundation

/// What happened. One record type covers services, expenses and the periods of
/// obligations; the kind decides which of its fields carry meaning.
public enum RecordKind: String, CaseIterable, Sendable {
    case maintenance     // a logged service, no catalogue behind it
    case repair
    case expense         // see ExpenseCategory
    case renewal         // one period of an obligation: a policy, an inspection, a tax payment

    /// Kinds whose amount is the point of the record, not an optional detail.
    public var needsAmount: Bool { self == .expense }
}

public enum ExpenseCategory: String, CaseIterable, Sendable {
    case parking, tolls, fine, wash, tyres, accessories, cleaning, other
}

/// What the owner reads distances in. Everything motlo stores is kilometres;
/// this only decides what a figure says and what a typed one means.
public enum DistanceUnit: String, CaseIterable, Sendable {
    case kilometers, miles

    private static let kilometersPerMile = 1.609344

    /// A stored distance, in this unit.
    public func value(kilometers: Int) -> Int {
        self == .miles ? Int((Double(kilometers) / Self.kilometersPerMile).rounded()) : kilometers
    }

    public func value(kilometers: Double) -> Double {
        self == .miles ? kilometers / Self.kilometersPerMile : kilometers
    }

    /// A distance the owner typed, as kilometres to store.
    public func kilometers(from value: Int) -> Int {
        self == .miles ? Int((Double(value) * Self.kilometersPerMile).rounded()) : value
    }
}
