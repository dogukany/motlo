//
//  Policy.swift
//  motlo
//
//  One insurance policy for one period. Renewing adds a new policy for the next
//  period rather than changing this one, so the history of what the car was
//  insured with, and for how much, stays. The premium is kept as an insurance
//  expense linked to the policy.
//

import Foundation
import SwiftData

@Model
final class Policy {
    var id: UUID = UUID()
    var coverageRaw: String = "liability"
    /// The owner's own name for it, when the coverage's name is not enough.
    var name: String?
    var insurer: String?
    var policyNumber: String?
    /// Both days are stored at their noon (`Calendar.noon(of:)`).
    var startDate: Date = Date.now
    var endDate: Date = Date.now
    /// Whether motlo sends notifications before `endDate`.
    var remindsBeforeEnd: Bool = true
    var notes: String?
    var createdAt: Date = Date.now

    var vehicle: Vehicle?
    /// The premium as it shows in the expenses; it stays there if the policy goes.
    @Relationship(deleteRule: .nullify, inverse: \Expense.policy)
    var premium: Expense?
    @Relationship(deleteRule: .cascade, inverse: \Attachment.policy)
    var attachments: [Attachment]? = []

    init(coverage: PolicyCoverage, vehicle: Vehicle? = nil) {
        self.id = UUID()
        self.coverageRaw = coverage.rawValue
        self.vehicle = vehicle
        self.createdAt = .now
    }
}

extension Policy {
    var coverage: PolicyCoverage {
        get { PolicyCoverage(rawValue: coverageRaw) ?? .other }
        set { coverageRaw = newValue.rawValue }
    }

    var premiumMinor: Int? { premium?.amountMinor }

    /// Whether a later policy of the same coverage has taken over from it.
    var isRenewed: Bool {
        let sameCoverage = (vehicle?.policies ?? []).filter { $0.coverageRaw == coverageRaw }
        return sameCoverage.contains { $0.startDate > startDate }
    }
}

/// What a policy covers. Generic: the third-party cover the law asks for,
/// comprehensive cover of the car itself, or anything else. Local names
/// ("Trafik sigortası", "Kasko") are translations in the String Catalog.
nonisolated enum PolicyCoverage: String, CaseIterable, Sendable {
    case liability, comprehensive, other
}
