//
//  PendingFiles.swift
//  motlo
//
//  A form's changes to its files, kept only when the form is saved.
//

import Foundation
import SwiftData

/// A form's files: those it already keeps, less any removed, and those added
/// since. Nothing is written until the form saves with `apply(to:)`.
struct PendingFiles {
    var added: [NewFile] = []
    var removed: Set<UUID> = []

    func kept(_ attachments: [Attachment]?) -> [Attachment] {
        (attachments ?? []).filter { !removed.contains($0.id) }.sorted { $0.createdAt < $1.createdAt }
    }

    /// Deletes the removed attachments and makes new ones kept with `owner`.
    /// The form saves them with the rest.
    func apply(to attachments: [Attachment]?, in context: ModelContext, owner: AttachmentOwner) {
        for attachment in attachments ?? [] where removed.contains(attachment.id) {
            context.delete(attachment)
        }
        for file in added {
            context.insert(Attachment(name: file.name, typeIdentifier: file.typeIdentifier, data: file.data, owner: owner))
        }
    }
}
