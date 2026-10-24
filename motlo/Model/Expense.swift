//
//  Expense.swift
//  motlo
//
//  Something paid for a vehicle: when, how much and in what currency, what
//  for, and optionally the odometer at the time, a note and its receipts. An
//  insurance premium is an expense linked to its document, so every total
//  counts it once. It may also be what completed a reminder, or have been paid
//  on a trip; deleting any of those leaves the expense in place.
//

import Foundation
import SwiftData

@Model
final class Expense {
    var id: UUID = UUID()
    var date: Date = Date.now
    /// In `currencyCode`'s minor unit (kuruş, cent); above zero.
    var amountMinor: Int = 0
    /// Copied from the vehicle when the expense is written down, and kept.
    var currencyCode: String = ""
    var categoryRaw: String = "other"
    var odometer: Int?
    var notes: String?
    var createdAt: Date = Date.now

    // The inverses are declared on the other side of each relationship.
    @Relationship(deleteRule: .nullify)
    var vehicle: Vehicle?
    /// Set when this is a document's cost, such as an insurance premium.
    @Relationship(deleteRule: .nullify)
    var document: Document?
    /// Set when writing this down completed a reminder.
    @Relationship(deleteRule: .nullify)
    var reminder: Reminder?
    /// The journey it was paid on, if any.
    @Relationship(deleteRule: .nullify)
    var trip: Trip?
    @Relationship(deleteRule: .cascade, inverse: \Attachment.expense)
    var attachments: [Attachment]? = []

    init(vehicle: Vehicle, category: ExpenseCategory = .other, amountMinor: Int = 0, date: Date = .now) {
        self.id = UUID()
        self.vehicle = vehicle
        self.currencyCode = vehicle.defaultCurrencyCode
        self.categoryRaw = category.rawValue
        self.amountMinor = amountMinor
        self.date = date
        self.createdAt = .now
    }
}

extension Expense {
    var category: ExpenseCategory {
        get { ExpenseCategory(rawValue: categoryRaw) ?? .other }
        set { categoryRaw = newValue.rawValue }
    }
}
