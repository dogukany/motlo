//
//  Vehicle.swift
//  motlo
//
//  The car itself: what to call it, the currency its new expenses start in and
//  the unit its readings are counted in. Everything else hangs off it: its
//  expenses, documents, reminders, odometer entries and trips, all deleted
//  with it.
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
    /// The currency a new expense starts in. Each expense keeps its own, so
    /// changing this never rewrites one already written down.
    var defaultCurrencyCode: String = "USD"
    /// A `DistanceUnit`, set from the device when the vehicle is added and kept:
    /// every reading of this vehicle is in it, whatever the phone's region is later.
    var distanceUnitRaw: String = DistanceUnit.kilometers.rawValue
    var createdAt: Date = Date.now

    @Relationship(deleteRule: .cascade, inverse: \Expense.vehicle)
    var expenses: [Expense]? = []
    @Relationship(deleteRule: .cascade, inverse: \Document.vehicle)
    var documents: [Document]? = []
    @Relationship(deleteRule: .cascade, inverse: \Reminder.vehicle)
    var reminders: [Reminder]? = []
    @Relationship(deleteRule: .cascade, inverse: \OdometerEntry.vehicle)
    var odometerEntries: [OdometerEntry]? = []
    @Relationship(deleteRule: .cascade, inverse: \Trip.vehicle)
    var trips: [Trip]? = []

    init(make: String = "", defaultCurrencyCode: String = Vehicle.localCurrencyCode, distanceUnit: DistanceUnit = .device) {
        self.id = UUID()
        self.make = make
        self.defaultCurrencyCode = defaultCurrencyCode
        self.distanceUnitRaw = distanceUnit.rawValue
        self.createdAt = .now
    }
}

/// What a vehicle's readings are counted in. Readings are stored as typed and
/// never converted; the unit only says what they mean.
nonisolated enum DistanceUnit: String, CaseIterable, Sendable {
    case kilometers, miles

    /// What a vehicle added on this device starts in: its region's measurement system.
    static var device: DistanceUnit {
        Locale.current.measurementSystem == .metric ? .kilometers : .miles
    }
}

extension Vehicle {
    /// What a new vehicle starts in: whatever the owner's region spends.
    static var localCurrencyCode: String {
        Locale.current.currency?.identifier ?? "USD"
    }

    var distanceUnit: DistanceUnit { DistanceUnit(rawValue: distanceUnitRaw) ?? .kilometers }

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

    /// What the vehicle cost in the calendar month of `date`, one sum per currency.
    func spent(inMonthOf date: Date) -> [String: Int] {
        spent(in: .month, of: date)
    }

    /// What the vehicle cost in the calendar year of `date`, one sum per currency.
    func spent(inYearOf date: Date) -> [String: Int] {
        spent(in: .year, of: date)
    }

    private func spent(in period: Calendar.Component, of date: Date) -> [String: Int] {
        (expenses ?? []).filter { Calendar.current.isDate($0.date, equalTo: date, toGranularity: period) }.totals
    }

    /// How far it has gone: the highest reading it has, entered on its own, with
    /// an expense or at either end of a trip. Readings are only ever added, so
    /// two phones writing at once never overwrite each other, and an older
    /// reading never pulls it back.
    var odometer: Int? {
        datedReadings.map(\.value).max()
    }

    /// The day of the highest reading: how current `odometer` is.
    var odometerDate: Date? {
        guard let odometer else { return nil }
        return datedReadings.filter { $0.value == odometer }.map(\.date).max()
    }

    /// How far it went in the calendar month of `date`: the highest reading
    /// less the highest from before the month began. Nil without one from before.
    func distance(inMonthOf date: Date) -> Int? {
        guard let odometer,
              let start = Calendar.current.dateInterval(of: .month, for: date)?.start,
              let before = datedReadings.filter({ $0.date < start }).map(\.value).max()
        else { return nil }
        return max(0, odometer - before)
    }

    /// Every positive reading with its day: entered on its own, with an
    /// expense, or at either end of a trip.
    private var datedReadings: [(value: Int, date: Date)] {
        let entered = (odometerEntries ?? []).map { (value: $0.value, date: $0.date) }
        let paid = (expenses ?? []).compactMap { expense in expense.odometer.map { (value: $0, date: expense.date) } }
        let driven = (trips ?? []).flatMap { trip in
            [
                trip.startOdometer.map { (value: $0, date: trip.startDate) },
                trip.endOdometer.map { (value: $0, date: trip.endDate ?? trip.startDate) },
            ]
        }
        return (entered + paid + driven.compactMap { $0 }).filter { $0.value > 0 }
    }

    /// The entry made on its own most recently, which the vehicle form corrects.
    var latestEntry: OdometerEntry? {
        (odometerEntries ?? []).max { ($0.date, $0.createdAt) < ($1.date, $1.createdAt) }
    }

    private var makeAndModel: String {
        [make, model ?? ""].map(\.trimmed).filter { !$0.isEmpty }.joined(separator: " ")
    }
}
