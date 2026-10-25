//
//  PendingFilesSection.swift
//  motlo
//
//  A form's files, gathered until it is saved (`PendingFiles`).
//

import SwiftUI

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
