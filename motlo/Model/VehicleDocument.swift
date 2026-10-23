//
//  VehicleDocument.swift
//  motlo
//
//  The car's paperwork: a policy, an inspection, a tax, its registration, or
//  anything else the owner keeps. Each has its kind, an optional name of the
//  owner's own ("Comprehensive"), who it is with, its number, its period, a
//  note and the files themselves. One with an end date can remind the owner
//  before it runs out.
//

import Foundation
import SwiftData

@Model
final class VehicleDocument {
    var id: UUID = UUID()
    var kindRaw: String = "other"
    /// The owner's own name for it; the kind's name when there is none.
    var name: String?
    /// Who it is with: the insurer, the inspection station, the office.
    var provider: String?
    /// The policy or document number.
    var reference: String?
    /// Both days are stored at their noon (`Calendar.noon(of:)`).
    var startDate: Date?
    var endDate: Date?
    /// Whether motlo reminds the owner before `endDate`.
    var remindsBeforeEnd: Bool = true
    var notes: String?
    var createdAt: Date = Date.now

    var vehicle: Vehicle?
    @Relationship(deleteRule: .cascade, inverse: \DocumentFile.document)
    var files: [DocumentFile]? = []

    init(kind: DocumentKind = .other, vehicle: Vehicle? = nil) {
        self.id = UUID()
        self.kindRaw = kind.rawValue
        self.vehicle = vehicle
        self.createdAt = .now
    }
}

extension VehicleDocument {
    var kind: DocumentKind {
        get { DocumentKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }

    /// Its end date, when it is one to be reminded of.
    var reminderDate: Date? { remindsBeforeEnd ? endDate : nil }

    /// Oldest first, as they were added.
    var sortedFiles: [DocumentFile] { (files ?? []).sorted { $0.createdAt < $1.createdAt } }
}

/// A file kept with a document: a photo, a PDF, a scan. Stored beside the
/// database rather than in it, and only on this phone.
@Model
final class DocumentFile {
    var id: UUID = UUID()
    var name: String = ""
    /// Its uniform type, such as "com.adobe.pdf".
    var typeIdentifier: String = "public.data"
    @Attribute(.externalStorage) var data: Data?
    var createdAt: Date = Date.now

    var document: VehicleDocument?

    init(name: String, typeIdentifier: String, data: Data) {
        self.id = UUID()
        self.name = name
        self.typeIdentifier = typeIdentifier
        self.data = data
        self.createdAt = .now
    }
}

/// What a document is. Generic on purpose: no country's names are built in.
/// The owner calls it what it is locally ("Comprehensive", "Road tax") in its name.
nonisolated enum DocumentKind: String, CaseIterable, Sendable {
    case insurance, inspection, tax, registration, other

    /// Whether it is with someone worth naming.
    var hasProvider: Bool { self != .tax }

    /// Whether a new one usually runs out, so it starts with an end date and a reminder.
    var usuallyEnds: Bool { self == .insurance || self == .inspection || self == .tax }
}

nonisolated extension Calendar {
    /// A day as motlo stores it: its noon. Midnight would read as the day before
    /// once the phone is in a time zone further west; noon stays the same day.
    func noon(of date: Date) -> Date {
        self.date(bySettingHour: 12, minute: 0, second: 0, of: startOfDay(for: date)) ?? date
    }
}
