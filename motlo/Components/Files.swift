import Foundation
import PDFKit
import QuickLook
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// A detail screen's files, saved as soon as they are added or removed.
struct AttachmentsSection: View {
    let attachments: [Attachment]?
    let owner: AttachmentOwner

    @Environment(\.modelContext) private var context
    @Environment(ProStore.self) private var pro
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @State private var preview: URL?
    @State private var deleting: Attachment?
    @State private var failure: PersistenceFailure?

    var body: some View {
        // A read-only car with no files would show an empty heading.
        if !sorted.isEmpty || !isLocked { section }
    }

    private var section: some View {
        Section("Files") {
            ForEach(sorted) { attachment in
                Button { preview = attachment.temporaryURL() } label: {
                    HStack(spacing: 12) {
                        FileThumbnail(data: attachment.data, typeIdentifier: attachment.typeIdentifier, side: 44)
                        Text(verbatim: attachment.name)
                            .lineLimit(1)
                            .foregroundStyle(Color.primary)
                    }
                }
                .swipeActions(edge: .trailing) {
                    Button("Delete", systemImage: "trash", role: .destructive) { deleting = attachment }
                }
            }
            if !isLocked { FileAddMenu(onAdd: add) }
        }
        .quickLookPreview($preview)
        .confirmsDelete($deleting)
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

/// Files as rows of an entry sheet's group: "Add" opens the scan, Photos and
/// Files menu; what was added is listed under it with its picture and name,
/// so it is known before saving, and can be taken back.
struct EntryFileRows: View {
    var title: LocalizedStringKey = "Files"
    let attachments: [Attachment]?
    @Binding var pending: PendingFiles

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        FileAddMenu { pending.added += $0 } label: {
            EntryRow(systemImage: "paperclip", title: Text(title)) {
                Text("Add").foregroundStyle(Color.brand)
            }
        }
        .buttonStyle(.plain)
        ForEach(pending.kept(attachments)) { attachment in
            row(name: attachment.name, data: attachment.data, type: attachment.typeIdentifier) {
                pending.removed.insert(attachment.id)
            }
        }
        ForEach(pending.added) { file in
            row(name: file.name, data: file.data, type: file.typeIdentifier) {
                pending.added.removeAll { $0.id == file.id }
            }
        }
    }

    private func row(name: String, data: Data?, type: String, remove: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            FileThumbnail(data: data, typeIdentifier: type)
            Text(verbatim: name).lineLimit(1).foregroundStyle(Color.ink)
            Spacer(minLength: 8)
            Button("Remove", systemImage: "xmark.circle.fill") {
                withAnimation(reduceMotion ? nil : .snappy(duration: 0.2), remove)
            }
            .labelStyle(.iconOnly)
            .font(.title3)
            .foregroundStyle(Color.inkMuted)
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Remove \(name)"))
        }
        .padding(.leading, 56)
        .padding(.trailing, 16)
        .padding(.bottom, 12)
    }
}

/// A file's small picture: the photo itself, a PDF's first page, or its type's symbol.
struct FileThumbnail: View {
    let data: Data?
    let typeIdentifier: String
    var side: CGFloat = 36

    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: Attachment.systemImage(typeIdentifier: typeIdentifier))
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color.inkMuted)
            }
        }
        .frame(width: side, height: side)
        .background(Color.tile)
        .clipShape(.rect(cornerRadius: side * 0.22, style: .continuous))
        .task(id: data) {
            guard let data, let type = UTType(typeIdentifier) else { return }
            let size = CGSize(width: side * 3, height: side * 3)
            image = await Task.detached { Self.thumbnail(of: data, type: type, size: size) }.value
        }
    }

    /// Off the main thread: decoding a large photo or PDF takes a moment.
    nonisolated private static func thumbnail(of data: Data, type: UTType, size: CGSize) -> UIImage? {
        if type.conforms(to: .image) {
            return UIImage(data: data)?.preparingThumbnail(of: size)
        }
        if type.conforms(to: .pdf) {
            return PDFDocument(data: data)?.page(at: 0)?.thumbnail(of: size, for: .cropBox)
        }
        return nil
    }
}

/// A file picked, not yet kept.
struct NewFile: Identifiable {
    /// A multi-page scan or a large photo fits.
    static let maxByteCount = 20_000_000

    let id = UUID()
    let name: String
    let typeIdentifier: String
    let data: Data

    init?(name: String, typeIdentifier: String, data: Data) {
        guard data.count <= Self.maxByteCount else { return nil }
        self.name = name
        self.typeIdentifier = typeIdentifier
        self.data = data
    }
}
