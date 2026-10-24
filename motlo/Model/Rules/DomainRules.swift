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
//  Each model's `validate()` checks what it holds.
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

/// Unset, or above zero: an optional reading, amount or interval.
nonisolated private func isPositiveIfSet(_ value: Int?) -> Bool { (value ?? 1) > 0 }

extension VehicleRecord {
    func validate() throws(DomainError) {
        guard let vehicle else { throw .noVehicle }
        guard isPositiveIfSet(amount) else { throw .amountNotPositive }
        // A cost comes with its currency; no cost, no currency.
        guard (amount == nil) == (currencyCode?.isEmpty ?? true) else { throw .costWithoutCurrency }
        guard isPositiveIfSet(odometer) else { throw .readingNotPositive }
        if kind == .odometer, odometer == nil { throw .readingMissing }
        let linked = [document?.vehicle, reminder?.vehicle, trip?.vehicle]
        guard linked.allSatisfy({ $0 == nil || $0 == vehicle }) else { throw .otherVehicle }
        for attachment in attachments ?? [] { try attachment.validate() }
    }
}

extension Document {
    func validate() throws(DomainError) {
        guard let vehicle else { throw .noVehicle }
        if kind == .registration {
            let another = (vehicle.documents ?? []).contains { $0.seriesKey != seriesKey && $0.kind == .registration }
            guard !another else { throw .secondRegistration }
        }
        guard (records ?? []).allSatisfy({ $0.vehicle == vehicle }) else { throw .otherVehicle }
        for attachment in attachments ?? [] { try attachment.validate() }
    }
}

extension Reminder {
    func validate() throws(DomainError) {
        guard vehicle != nil else { throw .noVehicle }
        guard dueDate != nil || dueOdometer != nil else { throw .reminderNotDue }
        guard isPositiveIfSet(dueOdometer) else { throw .readingNotPositive }
        guard isPositiveIfSet(repeatMonths), isPositiveIfSet(repeatDistance) else { throw .intervalNotPositive }
    }
}

extension Trip {
    func validate() throws(DomainError) {
        guard let vehicle else { throw .noVehicle }
        guard (endDate ?? startDate) >= startDate else { throw .tripEndsBeforeStart }
        guard isPositiveIfSet(startOdometer), isPositiveIfSet(endOdometer) else { throw .readingNotPositive }
        if let start = startOdometer, let end = endOdometer, end < start { throw .tripReadingsBackwards }
        if isUnderWay {
            let another = (vehicle.trips ?? []).contains { $0.id != id && $0.isUnderWay }
            guard !another else { throw .tripAlreadyUnderWay }
        }
    }
}

extension Attachment {
    func validate() throws(DomainError) {
        guard (record != nil) != (document != nil) else { throw .attachmentOwner }
    }
}
