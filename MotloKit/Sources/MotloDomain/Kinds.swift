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

public enum DistanceUnit: String, CaseIterable, Sendable {
    case kilometers
}

/// The colour the owner gives a vehicle, which is what the Garage wears. A
/// fixed set of car colours rather than a free picker: each one is deep enough
/// to carry white text and calm enough to fill half a screen.
public enum VehicleColor: String, CaseIterable, Sendable {
    case blue, navy, teal, green, red, maroon, graphite, black

    public static let `default` = VehicleColor.blue
}

public enum DocumentKind: String, CaseIterable, Sendable {
    case registration, insurancePolicy, inspectionReport, invoice, salesContract, warranty, other
}

/// How a reminder comes back once it is met. Obligations usually renew on a
/// period; a service usually comes back after a distance.
public enum ReminderRepeat: Hashable, Sendable {
    case never
    case months(Int)

    public static let options: [ReminderRepeat] = [.never, .months(6), .months(12), .months(24)]
}
