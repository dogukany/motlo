//
//  DomainRules.swift
//  motlo
//
//  The rules the store itself cannot hold, checked before a save: a cost, when
//  there is one, above zero and in a currency; readings above zero, and a
//  reading record with its reading; linked records on the same vehicle; a
//  file kept with exactly one record or document; a trip that ends after it
//  starts; one trip under way and one registration (one series of them) per vehicle; and a
//  reminder that is due by something.
//  The rules are pure; each model's `validate()` applies them to what it holds.
//

import Foundation

/// Why something cannot be saved as it is.
nonisolated enum DomainError: Error, Equatable, Sendable {
    case noVehicle
    case amountNotPositive
    case costWithoutCurrency
    case readingNotPositive
    case readingMissing
    case otherVehicle
    case attachmentOwner
    case tripEndsBeforeStart
    case tripReadingsBackwards
    case tripAlreadyUnderWay
    case secondRegistration
    case reminderNotDue
    case intervalNotPositive
}

nonisolated enum DomainRules {
    static func isPositive(_ value: Int) -> Bool { value > 0 }

    /// Unset, or above zero.
    static func isPositiveIfSet(_ value: Int?) -> Bool { value.map(isPositive) ?? true }

    /// A cost comes with its currency; no cost, no currency.
    static func costHasCurrency(amount: Int?, currency: String?) -> Bool {
        (amount == nil) == (currency?.isEmpty ?? true)
    }

    /// Every linked record that is set belongs to the owner's vehicle.
    static func belongToSameVehicle(_ owner: UUID, _ linked: [UUID?]) -> Bool {
        linked.allSatisfy { $0 == nil || $0 == owner }
    }

    static func hasExactlyOneOwner(hasRecord: Bool, hasDocument: Bool) -> Bool {
        hasRecord != hasDocument
    }

    static func endsAfterStart(start: Date, end: Date?) -> Bool {
        end.map { $0 >= start } ?? true
    }

    static func readingsInOrder(start: Int?, end: Int?) -> Bool {
        guard let start, let end else { return true }
        return end >= start
    }

    /// A trip may be under way only while no other trip of the vehicle is.
    static func canBeUnderWay(otherTripsUnderWay: Int) -> Bool { otherTripsUnderWay == 0 }

    static func canBeRegistration(otherRegistrations: Int) -> Bool { otherRegistrations == 0 }

    static func isDue(date: Date?, odometer: Int?) -> Bool { date != nil || odometer != nil }
}

// MARK: - Applied to the models

extension VehicleRecord {
    func validate() throws(DomainError) {
        guard let vehicle else { throw .noVehicle }
        guard DomainRules.isPositiveIfSet(amount) else { throw .amountNotPositive }
        guard DomainRules.costHasCurrency(amount: amount, currency: currencyCode) else {
            throw .costWithoutCurrency
        }
        guard DomainRules.isPositiveIfSet(odometer) else { throw .readingNotPositive }
        if kind == .odometer, odometer == nil { throw .readingMissing }
        let linked = [document?.vehicle?.id, reminder?.vehicle?.id, trip?.vehicle?.id]
        guard DomainRules.belongToSameVehicle(vehicle.id, linked) else { throw .otherVehicle }
        for attachment in attachments ?? [] { try attachment.validate() }
    }
}

extension Document {
    func validate() throws(DomainError) {
        guard let vehicle else { throw .noVehicle }
        if kind == .registration {
            let others = (vehicle.documents ?? []).filter { $0.seriesKey != seriesKey && $0.kind == .registration }
            guard DomainRules.canBeRegistration(otherRegistrations: others.count) else { throw .secondRegistration }
        }
        let linked = (records ?? []).map { $0.vehicle?.id }
        guard DomainRules.belongToSameVehicle(vehicle.id, linked) else { throw .otherVehicle }
        for attachment in attachments ?? [] { try attachment.validate() }
    }
}

extension Reminder {
    func validate() throws(DomainError) {
        guard vehicle != nil else { throw .noVehicle }
        guard DomainRules.isDue(date: dueDate, odometer: dueOdometer) else { throw .reminderNotDue }
        guard DomainRules.isPositiveIfSet(dueOdometer) else { throw .readingNotPositive }
        guard DomainRules.isPositiveIfSet(repeatMonths), DomainRules.isPositiveIfSet(repeatDistance) else {
            throw .intervalNotPositive
        }
    }
}

extension Trip {
    func validate() throws(DomainError) {
        guard let vehicle else { throw .noVehicle }
        guard DomainRules.endsAfterStart(start: startDate, end: endDate) else { throw .tripEndsBeforeStart }
        guard DomainRules.isPositiveIfSet(startOdometer), DomainRules.isPositiveIfSet(endOdometer) else {
            throw .readingNotPositive
        }
        guard DomainRules.readingsInOrder(start: startOdometer, end: endOdometer) else { throw .tripReadingsBackwards }
        if isUnderWay {
            let others = (vehicle.trips ?? []).filter { $0.id != id && $0.isUnderWay }
            guard DomainRules.canBeUnderWay(otherTripsUnderWay: others.count) else { throw .tripAlreadyUnderWay }
        }
    }
}

extension Attachment {
    func validate() throws(DomainError) {
        guard DomainRules.hasExactlyOneOwner(hasRecord: record != nil, hasDocument: document != nil) else {
            throw .attachmentOwner
        }
    }
}
