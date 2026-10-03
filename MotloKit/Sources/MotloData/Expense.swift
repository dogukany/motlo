//
//  Expense.swift
//  MotloData
//
//  Something paid for a vehicle: when, how much, what for, and optionally the
//  odometer at the time and a photo of the receipt.
//

import Foundation
import MotloDomain
import SwiftData

@Model
public final class Expense {
    public var id: UUID = UUID()
    public var date: Date = Date.now
    /// In the vehicle's currency, in its minor unit (kuruş, cent).
    public var amountMinor: Int = 0
    public var categoryRaw: String = "other"
    public var notes: String?
    public var odometer: Int?
    /// A JPEG, kept beside the store rather than in it; synced as a CloudKit asset.
    @Attribute(.externalStorage) public var receipt: Data?
    public var createdAt: Date = Date.now

    public var vehicle: Vehicle?

    public init(category: ExpenseCategory = .other, amountMinor: Int = 0,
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
    public var category: ExpenseCategory {
        get { ExpenseCategory(rawValue: categoryRaw) ?? .other }
        set { categoryRaw = newValue.rawValue }
    }

    public var entry: SpendingEntry {
        SpendingEntry(date: date, amountMinor: amountMinor,
                      currencyCode: vehicle?.currencyCode ?? "", category: category)
    }
}
