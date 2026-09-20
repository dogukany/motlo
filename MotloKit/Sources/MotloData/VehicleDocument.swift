//
//  VehicleDocument.swift
//  MotloData
//
//  A PDF or a photo, kept with the vehicle and, when it came in with one, with
//  its record.
//

import Foundation
import MotloDomain
import SwiftData

@Model
public final class VehicleDocument {
    public var id: UUID = UUID()
    public var kindRaw: String = "other"
    /// What the owner called it; the kind's name is used when it is empty.
    public var title: String?
    /// "pdf" or "jpeg" — what `data` holds.
    public var contentTypeRaw: String = "pdf"
    public var createdAt: Date = Date.now
    @Attribute(.externalStorage) public var data: Data?

    public var vehicle: Vehicle?
    public var record: VehicleRecord?

    public init(kindRaw: String, data: Data?, vehicle: Vehicle?, record: VehicleRecord? = nil) {
        self.id = UUID()
        self.kindRaw = kindRaw
        self.data = data
        self.vehicle = vehicle
        self.record = record
    }
}

extension VehicleDocument {
    public var kind: DocumentKind {
        get { DocumentKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }

    /// What `data` holds: a PDF, or a JPEG photo.
    public var isPDF: Bool { contentTypeRaw == "pdf" }

    public var fileExtension: String { isPDF ? "pdf" : "jpg" }
}
