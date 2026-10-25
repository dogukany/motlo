//
//  DocumentDetail.swift
//  motlo
//
//  One document in full: what it is, how long is left, who issued it, its
//  number and period, its note and files, which open in Quick Look and are
//  added in place, and the records written down for it: what was paid for it,
//  period after period. Anything that runs out is renewed from here, which
//  moves it on to its next period. Edited and deleted from here too.
//

import SwiftData
import SwiftUI

struct DocumentDetail: View {
    let document: Document

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppRouter.self) private var router
    @State private var confirmingDelete = false
    @State private var failure: PersistenceFailure?

    private var isInsurance: Bool { document.kind == .insurance }

    // Typed, so either way the words are looked up in the String Catalog.
    private var deleteTitle: LocalizedStringKey { isInsurance ? "Delete Policy" : "Delete Document" }
    private var numberTitle: LocalizedStringKey { isInsurance ? "Policy Number" : "Number" }
    private var endTitle: LocalizedStringKey { isInsurance ? "Ends" : "Valid Until" }
    private var startTitle: LocalizedStringKey {
        document.kind == .inspection ? "Inspection Date" : "Starts"
    }

    var body: some View {
        List {
            Section { summary }
            details
            if let notes = document.notes {
                Section("Note") { Text(notes) }
            }
            AttachmentsSection(attachments: document.attachments, owner: .document(document))
            if document.canRenew {
                Section {
                    Button("Renew", systemImage: "arrow.triangle.2.circlepath") { router.sheet = .renewing(document) }
                } footer: {
                    Text("Moves it on to its next period, starting the day this one ends. What was paid stays in its records.")
                }
            }
            Section {
                Button(deleteTitle, role: .destructive) { confirmingDelete = true }
            }
        }
        .navigationTitle(Text(verbatim: document.displayTitle))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { router.sheet = .editingDocument(document) }
            }
        }
        .alert(isInsurance ? Text("Delete this policy?") : Text("Delete this document?"), isPresented: $confirmingDelete) {
            Button(deleteTitle, role: .destructive, action: delete)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Its files go with it. Records written down for it stay.")
        }
        .persistenceAlert($failure)
    }

    /// What it is, its name, and how long is left.
    private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            // What it is is the title until the owner names it.
            Group {
                if document.title?.nonEmpty != nil {
                    Label { Text(document.kind.title) } icon: { Image(systemName: document.kind.systemImage) }
                } else {
                    Image(systemName: document.kind.systemImage)
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

            Text(verbatim: document.displayTitle)
                .font(.title2.weight(.semibold))

            if let remaining = UpcomingItem.document(document).remaining {
                Label {
                    Text(verbatim: remaining.text)
                } icon: {
                    Image(systemName: document.remindsBeforeExpiry ? "bell.fill" : "bell.slash")
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(remaining.status.style)
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var details: some View {
        let hasDetails = document.issuer != nil || document.number != nil || document.validFrom != nil
            || document.validUntil != nil
        if hasDetails {
            Section {
                if let issuer = document.issuer {
                    LabeledContent("Insurer") { Text(verbatim: issuer) }
                }
                if let number = document.number {
                    LabeledContent(numberTitle) {
                        Text(verbatim: number).textSelection(.enabled)
                    }
                }
                if let start = document.validFrom {
                    LabeledContent(startTitle, value: start.formatted(date: .long, time: .omitted))
                }
                if let end = document.validUntil {
                    LabeledContent(endTitle, value: end.formatted(date: .long, time: .omitted))
                }
            }
        }
        if !records.isEmpty {
            Section("Records") {
                ForEach(records, id: \.id) { record in
                    NavigationLink(value: record) { RecordRow(record: record) }
                }
            }
        }
    }

    /// What was written down for it, newest first.
    private var records: [VehicleRecord] {
        (document.records ?? []).sorted { ($0.date, $0.createdAt) > ($1.date, $1.createdAt) }
    }

    private func delete() {
        do {
            try context.deleteAndSave(document)
            dismiss()
        } catch {
            failure = PersistenceFailure(error, action: .delete)
        }
    }
}
