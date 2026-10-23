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
    /// Hands a new attachment to its record.
    let attach: (Attachment) -> Void

    @Environment(\.modelContext) private var context
    @State private var preview: URL?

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
                        context.delete(attachment)
                        try? context.save()
                    }
                }
            }
            FileAddMenu(onAdd: add) {
                Label("Add File", systemImage: "plus")
            }
        }
        .quickLookPreview($preview)
    }

    private var sorted: [Attachment] {
        (attachments ?? []).sorted { $0.createdAt < $1.createdAt }
    }

    private func add(_ files: [NewFile]) {
        for file in files {
            let attachment = Attachment(name: file.name, typeIdentifier: file.typeIdentifier, data: file.data)
            context.insert(attachment)
            attach(attachment)
        }
        try? context.save()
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

    /// Deletes the removed attachments and makes new ones, each handed to `attach`.
    func apply(to attachments: [Attachment]?, in context: ModelContext, attach: (Attachment) -> Void) {
        for attachment in attachments ?? [] where removed.contains(attachment.id) {
            context.delete(attachment)
        }
        for file in added {
            let attachment = Attachment(name: file.name, typeIdentifier: file.typeIdentifier, data: file.data)
            context.insert(attachment)
            attach(attachment)
        }
    }
}

/// The files field of a form.
struct FilesField: View {
    let attachments: [Attachment]?
    @Binding var pending: PendingFiles

    var body: some View {
        InputField(title: "Files") {
            VStack(spacing: 0) {
                ForEach(pending.kept(attachments)) { attachment in
                    row(name: attachment.name, systemImage: attachment.systemImage) {
                        pending.removed.insert(attachment.id)
                    }
                }
                ForEach(pending.added) { file in
                    row(name: file.name, systemImage: Attachment.systemImage(typeIdentifier: file.typeIdentifier)) {
                        pending.added.removeAll { $0.id == file.id }
                    }
                }
                FileAddMenu(onAdd: add) {
                    Label("Add File", systemImage: "plus")
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
                        .contentShape(.rect)
                }
            }
        }
    }

    private func add(_ files: [NewFile]) {
        pending.added += files
    }

    private func row(name: String, systemImage: String, remove: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Image(systemName: systemImage).foregroundStyle(.secondary)
            Text(verbatim: name).lineLimit(1)
            Spacer()
            Button(role: .destructive, action: remove) {
                Image(systemName: "minus.circle.fill")
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.red)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Remove \(name)"))
        }
        .frame(minHeight: 44)
        .overlay(alignment: .bottom) { Divider() }
    }
}
