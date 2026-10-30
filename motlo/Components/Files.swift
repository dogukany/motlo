import Foundation
import ImageIO
import MotloKit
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
    @State private var failure: PersistenceFailure?

    var body: some View {
        // A read-only car with no files would show an empty heading.
        if !sorted.isEmpty || !isLocked {
            // Nothing is presented from the Section itself: a List copies its
            // modifiers onto every row, and one row's preview closed another's.
            Section {
                ForEach(sorted) { AttachmentRow(attachment: $0) }
                if !isLocked { FileAddMenu(onAdd: add).persistenceAlert($failure) }
            } header: { SectionTitle("Files") }
        }
    }

    private var isLocked: Bool { vehicles.isLocked(owner.vehicle, isPro: pro.isPro) }

    private var sorted: [Attachment] {
        (attachments ?? []).sorted { $0.createdAt < $1.createdAt }
    }

    private func add(_ files: [NewFile]) {
        for file in files {
            context.insert(Attachment(name: file.name, typeIdentifier: file.typeIdentifier, data: file.data, owner: owner))
        }
        do {
            try context.saveOrRollback()
            Haptics.success()
        } catch {
            failure = PersistenceFailure(error)
        }
    }
}

/// One saved file: Quick Look on a tap, deleted with a swipe.
private struct AttachmentRow: View {
    let attachment: Attachment

    @State private var preview: URL?
    @State private var deleting: Attachment?

    var body: some View {
        Button { preview = attachment.temporaryURL() } label: {
            HStack(spacing: 12) {
                FileThumbnail(data: attachment.data, typeIdentifier: attachment.typeIdentifier, side: 44)
                Text(verbatim: attachment.name)
                    .lineLimit(1)
                    .foregroundStyle(Color.ink)
            }
        }
        // Not .destructive: that drops the row before the delete is confirmed.
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button("Delete", systemImage: "trash") { deleting = attachment }.tint(.red)
        }
        .quickLookPreview($preview)
        .confirmsDelete($deleting)
    }
}

/// A form's files: those it already keeps, less any removed, and those added
/// since. Nothing is written until the form saves with `apply(to:)`.
struct PendingFiles {
    var added: [NewFile] = []
    var removed: Set<UUID> = []

    var isEmpty: Bool { added.isEmpty && removed.isEmpty }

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
        .sensoryFeedback(.impact(weight: .light), trigger: pending.added.count + pending.removed.count)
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

/// A file picked, not yet kept. Nonisolated: photos are shrunk off the main thread.
nonisolated struct NewFile: Identifiable {
    /// A multi-page scan or a large photo fits.
    static let maxByteCount = 20_000_000
    /// The long side, in pixels, a receipt or a scanned page still reads at.
    static let maxPixels = 2048
    static let jpegQuality = 0.7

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

    /// A phone's own photo is several megabytes, and every one goes to the
    /// owner's iCloud. Kept as it came when shrinking saves nothing.
    init?(photo data: Data, name: String, typeIdentifier: String) {
        if let small = Self.shrunk(data), small.count < data.count {
            self.init(name: name, typeIdentifier: UTType.jpeg.identifier, data: small)
        } else {
            self.init(name: name, typeIdentifier: typeIdentifier, data: data)
        }
    }

    private static func shrunk(_ data: Data) -> Data? {
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            // Turned the way it was taken: the pixels alone are sideways.
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels,
        ] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options)
        else { return nil }
        return UIImage(cgImage: image).jpegData(compressionQuality: jpegQuality)
    }
}
