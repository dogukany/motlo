//
//  Attachment.swift
//  motlo
//
//  A file kept with a record or a document: a receipt with what was paid; the
//  policy, the registration or the inspection report with its document. It
//  belongs to exactly one of them and goes with it. The data is stored beside the database and syncs, with
//  the rest of the store, through the owner's private iCloud database.
//

import Foundation
import SwiftData

@Model
final class Attachment {
    var id: UUID = UUID()
    var name: String = ""
    /// Its uniform type, such as "com.adobe.pdf".
    var typeIdentifier: String = "public.data"
    @Attribute(.externalStorage) var data: Data?
    var byteCount: Int = 0
    var createdAt: Date = Date.now

    // Exactly one of these is set (`DomainRules`); the inverses are declared
    // on `VehicleRecord.attachments` and `Document.attachments`.
    @Relationship(deleteRule: .nullify)
    var record: VehicleRecord?
    @Relationship(deleteRule: .nullify)
    var document: Document?

    init(name: String, typeIdentifier: String, data: Data, owner: AttachmentOwner) {
        self.id = UUID()
        self.name = name
        self.typeIdentifier = typeIdentifier
        self.data = data
        self.byteCount = data.count
        self.createdAt = .now
        switch owner {
        case let .record(record): self.record = record
        case let .document(document): self.document = document
        }
    }
}

/// What a file is kept with.
enum AttachmentOwner {
    case record(VehicleRecord)
    case document(Document)
}

extension Vehicle {
    /// Every file kept with its documents and records, newest first.
    var files: [Attachment] {
        let fromDocuments = (documents ?? []).flatMap { $0.attachments ?? [] }
        let fromRecords = (records ?? []).flatMap { $0.attachments ?? [] }
        return (fromDocuments + fromRecords).sorted { $0.createdAt > $1.createdAt }
    }
}
