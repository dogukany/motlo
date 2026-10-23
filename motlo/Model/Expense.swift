//
//  Expense.swift
//  motlo
//
//  Something paid for a vehicle: when, how much, what for, and optionally the
//  odometer at the time, a note and its receipts. A policy's premium is an
//  expense too, linked back to the policy, so every total counts it once.
//

import Foundation
import SwiftData

@Model
final class Expense {
    var id: UUID = UUID()
    var date: Date = Date.now
    /// In the vehicle's currency, in its minor unit (kuruş, cent).
    var amountMinor: Int = 0
    var categoryRaw: String = "other"
    var notes: String?
    var odometer: Int?
    var createdAt: Date = Date.now

    var vehicle: Vehicle?
    /// Set when this is a policy's premium.
    var policy: Policy?
    @Relationship(deleteRule: .cascade, inverse: \Attachment.expense)
    var attachments: [Attachment]? = []

    init(category: ExpenseCategory = .other, amountMinor: Int = 0,
         date: Date = .now, vehicle: Vehicle? = nil) {
        self.id = UUID()
        self.categoryRaw = category.rawValue
        self.amountMinor = amountMinor
        self.date = date
        self.vehicle = vehicle
        self.createdAt = .now
    }
}

extension Expense {
    var category: ExpenseCategory {
        get { ExpenseCategory(rawValue: categoryRaw) ?? .other }
        set { categoryRaw = newValue.rawValue }
    }
}
