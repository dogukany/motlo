//
//  Vehicle.swift
//  MotloData
//
//  The car itself: what to call it, how far it has gone and what currency its
//  expenses are in.
//

import Foundation
import MotloDomain
import SwiftData

@Model
public final class Vehicle {
    public var id: UUID = UUID()
    public var nickname: String?
    public var make: String = ""
    public var model: String?
    public var modelYear: Int?
    public var plate: String?
    /// Every expense on this vehicle is in this currency. A car kept abroad
    /// keeps the currency it was bought in, so it belongs to the vehicle and
    /// not to the app. Fixed once the vehicle has expenses.
    public var currencyCode: String = "USD"
    /// The latest reading as the owner typed it — kilometres or miles, whichever
    /// their region uses. Nothing is converted.
    public var odometer: Int?
    public var createdAt: Date = Date.now

    @Relationship(deleteRule: .cascade, inverse: \Expense.vehicle)
    public var expenses: [Expense]? = []

    public init(make: String = "", currencyCode: String = Vehicle.localCurrencyCode) {
        self.id = UUID()
        self.make = make
        self.currencyCode = currencyCode
        self.createdAt = .now
    }
}

extension Vehicle {
    /// What a new vehicle starts in: whatever the owner's region spends.
    public static var localCurrencyCode: String {
        Locale.current.currency?.identifier ?? "USD"
    }

    /// The nickname if there is one, otherwise the make and model, otherwise the plate.
    public var displayName: String {
        if let nickname = nickname?.nonEmpty { return nickname }
        if !makeAndModel.isEmpty { return makeAndModel }
        return plate?.trimmed ?? ""
    }

    /// Make, model and year, without repeating whatever the name already says.
    public var subtitle: String {
        let hasNickname = nickname?.nonEmpty != nil
        return [hasNickname ? makeAndModel : nil, modelYear.map(String.init)]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }

    /// Newest first; same-day expenses newest entered first.
    public var sortedExpenses: [Expense] {
        (expenses ?? []).sorted { ($0.date, $0.createdAt) > ($1.date, $1.createdAt) }
    }

    /// The currency can change only while there is nothing to convert.
    public var canChangeCurrency: Bool { (expenses ?? []).isEmpty }

    /// Every expense as the sums see it.
    public var spending: [SpendingEntry] { (expenses ?? []).map(\.entry) }

    /// When an expense last carried a reading.
    public var lastReadingDate: Date? {
        sortedExpenses.first { $0.odometer != nil }?.date
    }

    /// Takes a reading from an expense; the vehicle's own only moves forward.
    public func noteReading(_ reading: Int?) {
        odometer = Odometer.raised(current: odometer, by: reading)
    }

    private var makeAndModel: String {
        [make, model ?? ""].map(\.trimmed).filter { !$0.isEmpty }.joined(separator: " ")
    }
}
