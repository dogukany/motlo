//
//  Obligations.swift
//  MotloDomain
//
//  What a vehicle is kept up to date on: its inspection, its policies, its tax,
//  and anything else the owner names. Each one is the vehicle's own item; the
//  category only decides its icon, its field labels and where a renewal starts.
//

import Foundation

public enum ObligationCategory: String, CaseIterable, Sendable {
    case inspection, insurance, tax, other

    /// A new policy starts when the old one ends; an inspection or a payment
    /// starts the day it is done.
    public var renewsFromPreviousEnd: Bool { self == .insurance }
}

/// The ready-made items. Their names are translations; none belongs to one country.
public enum ObligationTemplate: String, CaseIterable, Sendable {
    case inspection, liabilityInsurance, comprehensiveInsurance, vehicleTax

    public var category: ObligationCategory {
        switch self {
        case .inspection: .inspection
        case .liabilityInsurance, .comprehensiveInsurance: .insurance
        case .vehicleTax: .tax
        }
    }

    /// Switched on in the setup step. Tax starts off because not every country has one.
    public var isOnByDefault: Bool { self == .inspection || self == .liabilityInsurance }
}

/// Where an obligation's name comes from. The app turns the last two into words.
public enum ObligationName: Hashable, Sendable {
    case custom(String)
    case template(ObligationTemplate)
    case category(ObligationCategory)
}

/// One period of an obligation, as the calculations read it.
public struct RenewalSnapshot: Hashable, Sendable {
    public let date: Date
    public let validUntil: Date
    public let providerName: String?

    public init(date: Date, validUntil: Date, providerName: String? = nil) {
        self.date = date
        self.validUntil = validUntil
        self.providerName = providerName
    }
}

public struct ObligationSnapshot: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let vehicleID: UUID
    public let category: ObligationCategory
    public let isTracked: Bool
    public let createdAt: Date
    public let setupDueDate: Date?
    public let renewals: [RenewalSnapshot]

    public init(id: UUID, vehicleID: UUID, category: ObligationCategory, isTracked: Bool,
                createdAt: Date, setupDueDate: Date?, renewals: [RenewalSnapshot]) {
        self.id = id
        self.vehicleID = vehicleID
        self.category = category
        self.isTracked = isTracked
        self.createdAt = createdAt
        self.setupDueDate = setupDueDate
        self.renewals = renewals
    }

    /// The period that reaches furthest. A policy entered late for an earlier
    /// year never pulls the date back.
    public var currentRenewal: RenewalSnapshot? {
        renewals.max { $0.validUntil < $1.validUntil }
    }

    /// When it runs out: the furthest of its renewals and the date given when
    /// tracking started, so a past period logged for its history never pulls
    /// the date back. nil means it is waiting for a date.
    public var dueDate: Date? {
        [currentRenewal?.validUntil, setupDueDate].compactMap { $0 }.max()
    }

    /// The renewal the date comes from; nil when the setup date decides it.
    public var datingRenewal: RenewalSnapshot? {
        guard let current = currentRenewal, let setupDueDate else { return currentRenewal }
        return current.validUntil >= setupDueDate ? current : nil
    }
}

/// A vehicle's due items: everything the notification plan needs to know.
public struct VehicleDueSnapshot: Hashable, Sendable {
    public let vehicleID: UUID
    public let items: [DueItem]

    public init(vehicleID: UUID, items: [DueItem]) {
        self.vehicleID = vehicleID
        self.items = items
    }
}

extension Calendar {
    /// A day as motlo stores it: its noon. Midnight would read as the day before
    /// once the phone is in a time zone further west; noon stays the same day
    /// wherever it is read.
    public func noon(of date: Date) -> Date {
        self.date(bySettingHour: 12, minute: 0, second: 0, of: startOfDay(for: date)) ?? date
    }
}
