//
//  Kinds.swift
//  MotloDomain
//
//  What motlo tracks. The concepts are English; local names such as "MTV" or
//  "Kasko" are their translations, resolved in the app's String Catalog.
//

import Foundation

/// What happened. One record type covers services, obligations and spending;
/// the kind decides which of its fields carry meaning.
public enum RecordKind: String, CaseIterable, Sendable {
    case maintenance     // a logged service, no catalogue behind it
    case repair
    case inspection      // periodic roadworthiness test (TR: muayene)
    case insurance       // see InsuranceCoverage
    case tax             // annual vehicle tax (TR: MTV)
    case fuel            // a fill-up or a charge
    case expense         // see ExpenseCategory
    case other

    /// Kinds that cover a period and so can renew: they carry a `validUntil`
    /// and can stand behind a reminder.
    public var isObligation: Bool {
        switch self {
        case .inspection, .insurance, .tax: true
        default: false
        }
    }

    /// Kinds whose amount is the point of the record, not an optional detail.
    public var needsAmount: Bool {
        switch self {
        case .fuel, .expense, .tax: true
        default: false
        }
    }
}

/// What a reminder is for. Every kind maps onto the record the owner logs when
/// the obligation is met, which is how a reminder rolls forward.
public enum ReminderKind: String, CaseIterable, Sendable {
    case inspection, insurance, tax, maintenance, other

    public var recordKind: RecordKind {
        switch self {
        case .inspection: .inspection
        case .insurance: .insurance
        case .tax: .tax
        case .maintenance: .maintenance
        case .other: .other
        }
    }

    public var isObligation: Bool { recordKind.isObligation }
}

public enum InsuranceCoverage: String, CaseIterable, Sendable {
    case liability       // mandatory third party (TR: trafik sigortası)
    case comprehensive   // optional (TR: kasko)
    case other
}

public enum ExpenseCategory: String, CaseIterable, Sendable {
    case parking, tolls, fine, wash, tyres, accessories, cleaning, other
}

public enum FuelType: String, CaseIterable, Sendable {
    case petrol, diesel, lpg, hybrid, electric, other

    /// What a fill-up is measured in.
    public var isElectric: Bool { self == .electric }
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

public enum DocumentKind: String, CaseIterable, Sendable {
    case registration, insurancePolicy, inspectionReport, invoice, salesContract, warranty, other
}
