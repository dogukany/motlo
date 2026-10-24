//
//  Attachment.swift
//  motlo
//
//  A file kept with a record: a receipt or a report with an expense, a scan
//  or the policy itself with a document. It belongs to exactly one of them
//  and goes with it. The data is stored beside the database and syncs, with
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
    // on `Expense.attachments` and `Document.attachments`.
    @Relationship(deleteRule: .nullify)
    var expense: Expense?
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
        case let .expense(expense): self.expense = expense
        case let .document(document): self.document = document
        }
    }
}

/// The one record a file is kept with.
enum AttachmentOwner {
    case expense(Expense)
    case document(Document)
}

extension Vehicle {
    /// Every file kept with its documents and expenses, newest first.
    var files: [Attachment] {
        let fromDocuments = (documents ?? []).flatMap { $0.attachments ?? [] }
        let fromExpenses = (expenses ?? []).flatMap { $0.attachments ?? [] }
        return (fromDocuments + fromExpenses).sorted { $0.createdAt > $1.createdAt }
    }
}
