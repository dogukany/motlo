//
//  DocumentsView.swift
//  motlo
//
//  A car's documents, behind the Garage's Documents card: its current papers
//  (the registration first), its current insurance policies, then every file
//  kept with its records (a scan, a policy document, a receipt, an inspection
//  report), newest first, each under what it is kept with. A file opens in
//  Quick Look; it is added from its document or expense. The + adds a document.
//

import QuickLook
import SwiftData
import SwiftUI

struct DocumentsList: View {
    let vehicle: Vehicle

    @Environment(\.modelContext) private var context
    @State private var preview: URL?
    @State private var adding = false
    @State private var failure: PersistenceFailure?

    var body: some View {
        let documents: [Document] = vehicle.currentDocuments
        let papers = documents.filter { $0.kind != .insurance }
        let policies = documents.filter { $0.kind == .insurance }
        let files = vehicle.files

        Group {
            if documents.isEmpty && files.isEmpty {
                ContentUnavailableView {
                    Label("No documents yet", systemImage: "doc.text")
                } description: {
                    Text("Your registration and other papers, your policies, and the files you keep with your records appear here.")
                }
            } else {
                List {
                    if !papers.isEmpty {
                        Section("Papers") {
                            ForEach(papers, id: \.id) { paper in
                                NavigationLink(value: paper) { DocumentRow(document: paper) }
                                    .listRowBackground(Color.surface)
                            }
                        }
                    }
                    if !policies.isEmpty {
                        Section("Policies") {
                            ForEach(policies, id: \.id) { policy in
                                NavigationLink(value: policy) { PeriodRow(document: policy) }
                                    .listRowBackground(Color.surface)
                            }
                        }
                    }
                    if !files.isEmpty {
                        Section("Files") {
                            ForEach(files) { file in
                                Button { preview = file.temporaryURL() } label: { FileRow(attachment: file) }
                                    .listRowBackground(Color.surface)
                                    .swipeActions(edge: .trailing) {
                                        Button("Delete", systemImage: "trash", role: .destructive) { delete(file) }
                                    }
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .background(Color.canvas)
                .listSectionSpacing(.compact)
            }
        }
        .quickLookPreview($preview)
        .persistenceAlert($failure)
        .navigationTitle("Documents")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Add Document", systemImage: "plus") { adding = true }
            }
        }
        .sheet(isPresented: $adding) {
            DocumentEditor(vehicle: vehicle, kind: vehicle.hasRegistration ? .other : .registration)
        }
    }

    private func delete(_ file: Attachment) {
        do {
            try context.deleteAndSave(file)
        } catch {
            failure = PersistenceFailure(error, action: .delete)
        }
    }
}

/// A file: what kind it is, its name, and what it is kept with and since when.
struct FileRow: View {
    let attachment: Attachment

    var body: some View {
        HStack(spacing: 12) {
            RowIcon(systemName: attachment.systemImage)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: attachment.name.nonEmpty ?? String(localized: "Untitled"))
                    .font(.subheadline.weight(.semibold))
                Text(verbatim: [owner, attachment.createdAt.short].compactMap { $0 }.joined(separator: " · "))
                    .font(.footnote)
                    .foregroundStyle(Color.inkMuted)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color.ink)
        .padding(.vertical, 2)
        .contentShape(.rect)
    }

    private var owner: String? {
        if let document = attachment.document { return document.displayTitle }
        if let expense = attachment.expense {
            return expense.notes ?? expense.document?.displayTitle ?? String(localized: expense.category.title)
        }
        return nil
    }
}

/// A document: what it is, its number, and until when.
struct DocumentRow: View {
    let document: Document

    var body: some View {
        HStack(spacing: 12) {
            RowIcon(systemName: document.systemImage)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: document.displayTitle)
                    .font(.subheadline.weight(.semibold))
                let detail = [document.number, document.validUntil.map { String(localized: "Until \($0.short)") }]
                    .compactMap { $0 }
                    .joined(separator: " · ")
                if !detail.isEmpty {
                    Text(verbatim: detail)
                        .font(.footnote)
                        .foregroundStyle(Color.inkMuted)
                }
            }
            .lineLimit(1)
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color.ink)
        .padding(.vertical, 2)
        .contentShape(.rect)
    }
}
