//
//  AttachmentsSection.swift
//  motlo
//
//  The files kept with a record. In a detail screen they open in Quick Look,
//  are swiped away, and more are added in place. In a form they are gathered
//  first and kept only when the form is saved.
//

import QuickLook
import SwiftData
import SwiftUI

/// A detail screen's files, saved as soon as they are added or removed.
struct AttachmentsSection: View {
    let attachments: [Attachment]?
    /// The record a new file is kept with.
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
            FileAddMenu(onAdd: add) {
                Label("Add File", systemImage: "plus")
            }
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

/// A form's files section: those already kept, those added since, and the
/// way to add more. Swiped away until the form is saved.
struct PendingFilesSection: View {
    let attachments: [Attachment]?
    @Binding var pending: PendingFiles

    var body: some View {
        Section("Files") {
            ForEach(pending.kept(attachments)) { attachment in
                row(name: attachment.name, systemImage: attachment.systemImage)
                    .swipeActions { remove { pending.removed.insert(attachment.id) } }
            }
            ForEach(pending.added) { file in
                row(name: file.name, systemImage: Attachment.systemImage(typeIdentifier: file.typeIdentifier))
                    .swipeActions { remove { pending.added.removeAll { $0.id == file.id } } }
            }
            FileAddMenu(onAdd: add) {
                Label("Add File", systemImage: "plus")
            }
        }
    }

    private func add(_ files: [NewFile]) {
        pending.added += files
    }

    private func row(name: String, systemImage: String) -> some View {
        Label {
            Text(verbatim: name).lineLimit(1)
        } icon: {
            Image(systemName: systemImage).foregroundStyle(.secondary)
        }
    }

    private func remove(_ action: @escaping () -> Void) -> some View {
        Button("Remove", systemImage: "trash", role: .destructive, action: action)
    }
}
