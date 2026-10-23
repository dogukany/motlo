//
//  Vehicle.swift
//  motlo
//
//  The car itself: what to call it and what currency its money is in. Everything
//  else hangs off it: its expenses, policies, reminders and odometer readings,
//  all deleted with it.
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
    /// Every amount on this vehicle is in this currency. A car kept abroad keeps
    /// the currency it was bought in, so it belongs to the vehicle and not to
    /// the app. Fixed once the vehicle has expenses.
    var currencyCode: String = "USD"
    var createdAt: Date = Date.now

    @Relationship(deleteRule: .cascade, inverse: \Expense.vehicle)
    var expenses: [Expense]? = []
    @Relationship(deleteRule: .cascade, inverse: \Policy.vehicle)
    var policies: [Policy]? = []
    @Relationship(deleteRule: .cascade, inverse: \Reminder.vehicle)
    var reminders: [Reminder]? = []
    @Relationship(deleteRule: .cascade, inverse: \OdometerReading.vehicle)
    var odometerReadings: [OdometerReading]? = []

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

    /// The currency can change only while there is nothing to convert.
    var canChangeCurrency: Bool { (expenses ?? []).isEmpty && (policies ?? []).allSatisfy { $0.premiumMinor == nil } }

    /// What the vehicle cost in the calendar month of `date`, in its currency's minor units.
    func spent(inMonthOf date: Date) -> Int {
        (expenses ?? [])
            .filter { Calendar.current.isDate($0.date, equalTo: date, toGranularity: .month) }
            .reduce(0) { MinorUnits.add($0, $1.amountMinor) }
    }

    /// How far it has gone: the highest reading it has, typed on its own or
    /// with an expense. Readings are only ever added, so two phones writing at
    /// once never overwrite each other, and an older reading never pulls it back.
    var odometer: Int? {
        let readings = (odometerReadings ?? []).map(\.value) + (expenses ?? []).compactMap(\.odometer)
        return readings.filter { $0 > 0 }.max()
    }

    /// The reading typed on its own most recently, which the vehicle form corrects.
    var latestReading: OdometerReading? {
        (odometerReadings ?? []).max { ($0.date, $0.createdAt) < ($1.date, $1.createdAt) }
    }

    private var makeAndModel: String {
        [make, model ?? ""].map(\.trimmed).filter { !$0.isEmpty }.joined(separator: " ")
    }
}
