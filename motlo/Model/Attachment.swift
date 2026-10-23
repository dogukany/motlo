//
//  Attachment.swift
//  motlo
//
//  A file kept with a record: a receipt with an expense, the policy document
//  with a policy, the inspection report with a reminder. It belongs to exactly
//  one of them and goes with it. The data is stored beside the database and
//  synced as a file.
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
    var createdAt: Date = Date.now

    var expense: Expense?
    var policy: Policy?
    var reminder: Reminder?

    init(name: String, typeIdentifier: String, data: Data) {
        self.id = UUID()
        self.name = name
        self.typeIdentifier = typeIdentifier
        self.data = data
        self.createdAt = .now
    }
}
