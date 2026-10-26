import Foundation
import QuickLook
import SwiftData
import SwiftUI

/// A detail screen's files, saved as soon as they are added or removed.
struct AttachmentsSection: View {
    let attachments: [Attachment]?
    /// What a new file is kept with.
    let owner: AttachmentOwner

    @Environment(\.modelContext) private var context
    @Environment(ProStore.self) private var pro
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @State private var preview: URL?
    @State private var deleting: Attachment?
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
                    Button("Delete", systemImage: "trash", role: .destructive) { deleting = attachment }
                }
            }
            if !isLocked { FileAddMenu(onAdd: add) }
        }
        .quickLookPreview($preview)
        .confirmsDelete($deleting, title: Text("Delete this file?"), message: Text("It can't be brought back."),
                        button: Text("Delete File"))
        .persistenceAlert($failure)
    }

    private var isLocked: Bool {
        owner.vehicle.map { vehicles.isLocked($0, isPro: pro.isPro) } ?? false
    }

    private var sorted: [Attachment] {
        (attachments ?? []).sorted { $0.createdAt < $1.createdAt }
    }

    private func add(_ files: [NewFile]) {
        for file in files {
            context.insert(Attachment(name: file.name, typeIdentifier: file.typeIdentifier, data: file.data, owner: owner))
        }
        do {
            try context.saveOrRollback()
        } catch {
            failure = PersistenceFailure(error)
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
            FileAddMenu(onAdd: add)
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

/// A file on its way into a record.
struct NewFile: Identifiable {
    /// The largest file motlo keeps: a multi-page scan or a large photo fits.
    static let maxByteCount = 20_000_000

    let id = UUID()
    let name: String
    let typeIdentifier: String
    let data: Data

    /// Nil when it is too large to keep.
    init?(name: String, typeIdentifier: String, data: Data) {
        guard data.count <= Self.maxByteCount else { return nil }
        self.name = name
        self.typeIdentifier = typeIdentifier
        self.data = data
    }
}
