//
//  AttachmentsSection.swift
//  motlo
//
//  The files kept with a record or a document, in its detail screen: they
//  open in Quick Look, are swiped away, and more are added in place. A form
//  gathers its files first instead (`PendingFilesSection`).
//

import QuickLook
import SwiftData
import SwiftUI

/// A detail screen's files, saved as soon as they are added or removed.
struct AttachmentsSection: View {
    let attachments: [Attachment]?
    /// What a new file is kept with.
    let owner: AttachmentOwner

    @Environment(\.modelContext) private var context
    @State private var preview: URL?
    @State private var failure: PersistenceFailure?

    var body: some View {
        Section("Files") {
            ForEach(sorted) { attachment in
                Button { preview = attachment.temporaryURL() } label: {
                    Label {
                        Text(verbatim: attachment.name).foregroundStyle(Color.primary)
                    } icon: {
                        Image(systemName: attachment.systemImage)
                    }
                }
                .swipeActions(edge: .trailing) {
                    Button("Delete", systemImage: "trash", role: .destructive) {
                        do {
                            try context.deleteAndSave(attachment)
                        } catch {
                            failure = PersistenceFailure(error, action: .delete)
                        }
                    }
                }
            }
            FileAddMenu(onAdd: add)
        }
        .quickLookPreview($preview)
        .persistenceAlert($failure)
    }

    private var sorted: [Attachment] {
        (attachments ?? []).sorted { $0.createdAt < $1.createdAt }
    }

    private func add(_ files: [NewFile]) {
        do {
            for file in files {
                let attachment = Attachment(name: file.name, typeIdentifier: file.typeIdentifier, data: file.data,
                                            owner: owner)
                context.insert(attachment)
                try attachment.validate()
            }
            try context.save()
        } catch {
            context.rollback()
            failure = PersistenceFailure(error)
        }
    }
}
