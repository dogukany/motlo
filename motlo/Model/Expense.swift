//
//  Expense.swift
//  motlo
//
//  Something paid for a vehicle: when, how much, what for, and optionally the
//  odometer at the time and a photo of the receipt.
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
    /// A JPEG, kept beside the store rather than in it; synced as a CloudKit asset.
    @Attribute(.externalStorage) var receipt: Data?
    var createdAt: Date = Date.now

    var vehicle: Vehicle?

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

    var entry: SpendingEntry {
        SpendingEntry(date: date, amountMinor: amountMinor,
                      currencyCode: vehicle?.currencyCode ?? "", category: category)
    }
}
