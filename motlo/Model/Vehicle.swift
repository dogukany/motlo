//
//  Vehicle.swift
//  motlo
//
//  The car itself: what to call it, how far it has gone, what currency its
//  expenses are in, and its paperwork.
//

import Foundation
import SwiftData

@Model
final class Vehicle {
    var id: UUID = UUID()
    var nickname: String?
    var make: String = ""
    var model: String?
    var modelYear: Int?
    var plate: String?
    /// Every expense on this vehicle is in this currency. A car kept abroad
    /// keeps the currency it was bought in, so it belongs to the vehicle and
    /// not to the app. Fixed once the vehicle has expenses.
    var currencyCode: String = "USD"
    /// The latest reading as the owner typed it — kilometres or miles, whichever
    /// their region uses. Nothing is converted.
    var odometer: Int?
    var createdAt: Date = Date.now

    @Relationship(deleteRule: .cascade, inverse: \Expense.vehicle)
    var expenses: [Expense]? = []
    @Relationship(deleteRule: .cascade, inverse: \VehicleDocument.vehicle)
    var documents: [VehicleDocument]? = []

    init(make: String = "", currencyCode: String = Vehicle.localCurrencyCode) {
        self.id = UUID()
        self.make = make
        self.currencyCode = currencyCode
        self.createdAt = .now
    }
}

extension Vehicle {
    /// What a new vehicle starts in: whatever the owner's region spends.
    static var localCurrencyCode: String {
        Locale.current.currency?.identifier ?? "USD"
    }

    /// The nickname if there is one, otherwise the make and model, otherwise the plate.
    var displayName: String {
        if let nickname = nickname?.nonEmpty { return nickname }
        if !makeAndModel.isEmpty { return makeAndModel }
        return plate?.trimmed ?? ""
    }

    /// Make, model and year, without repeating whatever the name already says.
    var subtitle: String {
        let hasNickname = nickname?.nonEmpty != nil
        return [hasNickname ? makeAndModel : nil, modelYear.map(String.init)]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }

    /// Newest first; same-day expenses newest entered first.
    var sortedExpenses: [Expense] {
        (expenses ?? []).sorted { ($0.date, $0.createdAt) > ($1.date, $1.createdAt) }
    }

    /// Its documents, the nearest end date first; those without one last, in
    /// the order they were added.
    var sortedDocuments: [VehicleDocument] {
        (documents ?? []).sorted { lhs, rhs in
            switch (lhs.endDate, rhs.endDate) {
            case let (left?, right?) where left != right: left < right
            case (.some, nil): true
            case (nil, .some): false
            default: lhs.createdAt < rhs.createdAt
            }
        }
    }

    /// The documents it reminds about, the nearest end date first.
    var reminders: [VehicleDocument] { sortedDocuments.filter { $0.reminderDate != nil } }

    /// The currency can change only while there is nothing to convert.
    var canChangeCurrency: Bool { (expenses ?? []).isEmpty }

    /// What the vehicle cost in the calendar month of `date`, in its currency's minor units.
    func spent(inMonthOf date: Date) -> Int {
        (expenses ?? [])
            .filter { Calendar.current.isDate($0.date, equalTo: date, toGranularity: .month) }
            .reduce(0) { MinorUnits.add($0, $1.amountMinor) }
    }

    /// Takes a reading from an expense; the vehicle's own only moves forward.
    func noteReading(_ reading: Int?) {
        odometer = Odometer.raised(current: odometer, by: reading)
    }

    private var makeAndModel: String {
        [make, model ?? ""].map(\.trimmed).filter { !$0.isEmpty }.joined(separator: " ")
    }
}
