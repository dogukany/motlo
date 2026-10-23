//
//  DocumentDetail.swift
//  motlo
//
//  One document in full: how long is left when it reminds, who it is with, its
//  number and period, its files and note. A file opens in Quick Look; more are
//  added here. The next period starts from here when it is renewed, and the
//  document is edited and deleted from here too.
//

import QuickLook
import SwiftData
import SwiftUI

struct DocumentDetail: View {
    let document: VehicleDocument

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var sheet: Sheet?
    @State private var confirmingDelete = false
    @State private var preview: URL?

    private enum Sheet: Identifiable {
        case edit, renew
        var id: Self { self }
    }

    var body: some View {
        List {
            Section { summary }
            details
            files
            if let notes = document.notes {
                Section("Note") { Text(notes) }
            }
            if document.endDate != nil {
                Section {
                    Button("Start a New Period", systemImage: "arrow.triangle.2.circlepath") { sheet = .renew }
                } footer: {
                    Text("When it is renewed: the new period starts where this one ends.")
                }
            }
            Section {
                Button("Delete Document", role: .destructive) { confirmingDelete = true }
            }
        }
        .navigationTitle(Text(verbatim: document.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { sheet = .edit }
            }
        }
        .sheet(item: $sheet) { sheet in
            if let vehicle = document.vehicle {
                DocumentEditor(vehicle: vehicle, document: document, mode: sheet == .edit ? .edit : .renew)
            }
        }
        .quickLookPreview($preview)
        .confirmationDialog("Delete this document?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete Document", role: .destructive) {
                context.delete(document)
                try? context.save()
                dismiss()
            }
        } message: {
            Text("Its files are deleted too.")
        }
    }

    /// Its kind, its name, and how long is left when it reminds.
    private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label {
                Text(document.kind.title)
            } icon: {
                Image(systemName: document.kind.systemImage)
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

            Text(verbatim: document.title)
                .font(.title2.weight(.semibold))

            if let end = document.reminderDate, let days = document.daysLeft {
                Label {
                    Text(verbatim: Due.remainingText(daysLeft: days, until: end))
                } icon: {
                    Image(systemName: "bell.fill")
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Due.status(daysLeft: days).style)
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var details: some View {
        Section {
            if let provider = document.provider {
                LabeledContent { Text(verbatim: provider) } label: { Text(document.kind.providerLabel) }
            }
            if let reference = document.reference {
                LabeledContent {
                    Text(verbatim: reference).textSelection(.enabled)
                } label: {
                    Text(document.kind.referenceLabel)
                }
            }
            if let start = document.startDate {
                LabeledContent {
                    Text(start.formatted(date: .long, time: .omitted))
                } label: {
                    Text(document.kind.startLabel)
                }
            }
            if let end = document.endDate {
                LabeledContent {
                    Text(end.formatted(date: .long, time: .omitted))
                } label: {
                    Text(document.kind.endLabel)
                }
            }
        }
    }

    private var files: some View {
        Section("Files") {
            ForEach(document.sortedFiles) { file in
                Button { preview = file.temporaryURL() } label: {
                    Label {
                        Text(verbatim: file.name).foregroundStyle(Color.primary)
                    } icon: {
                        Image(systemName: file.systemImage)
                    }
                }
                .swipeActions(edge: .trailing) {
                    Button("Delete", systemImage: "trash", role: .destructive) {
                        context.delete(file)
                        try? context.save()
                    }
                }
            }
            FileAddMenu(onAdd: add) {
                Label("Add File", systemImage: "plus")
            }
        }
    }

    private func add(_ newFiles: [NewFile]) {
        for file in newFiles {
            let kept = DocumentFile(name: file.name, typeIdentifier: file.typeIdentifier, data: file.data)
            context.insert(kept)
            kept.document = document
        }
        try? context.save()
    }
}
