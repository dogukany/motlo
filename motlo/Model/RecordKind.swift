//
//  RecordKind.swift
//  motlo
//
//  What a record is. The concepts are English; local names such as "Kasko"
//  or "MTV" are translations in the app's String Catalog.
//

nonisolated enum RecordKind: String, CaseIterable, Sendable {
    case fuel, maintenance, repair, inspection, insurance, tax, parking, toll, odometer, other

    /// What can be written down as something paid: everything but a bare reading.
    static let costKinds = allCases.filter { $0 != .odometer }
}
