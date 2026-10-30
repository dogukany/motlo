import MotloKit
import SwiftUI

struct DocumentDetail: View {
    let document: Document

    @Environment(\.dismiss) private var dismiss
    @Environment(AppRouter.self) private var router
    @State private var deleting: Document?

    // Typed, so either way the words are looked up in the String Catalog.
    private var deleteTitle: LocalizedStringKey {
        document.kind == .insurance ? "Delete Policy" : "Delete Document"
    }

    var body: some View {
        List {
            Section {
                DetailSummary(item: .document(document)) { RemainingLabel(end: document.validUntil, reminds: document.remindsBeforeExpiry) }
            }
            details
            if !document.sortedContacts.isEmpty {
                Section {
                    ForEach(document.sortedContacts) { contact in
                        ContactRow(contact: contact)
                    }
                } header: { SectionTitle("Contacts") }
            }
            if let notes = document.notes {
                Section { Text(notes) } header: { SectionTitle("Note") }
            }
            AttachmentsSection(attachments: document.attachments, owner: .document(document))
            if document.canRenew {
                Section {
                    Button("Renew", systemImage: "arrow.triangle.2.circlepath") { router.sheet = .renewing(document) }
                } footer: {
                    Text("Moves it on to its next period, starting the day this one ends.")
                }
            }
            Section {
                Button(deleteTitle, role: .destructive) { deleting = document }
            }
        }
        .screenList()
        .navigationTitle(Text(verbatim: document.displayTitle))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { router.sheet = .editingDocument(document) }
            }
        }
        .confirmsDelete($deleting) { dismiss() }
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
                    LabeledContent(document.kind.numberTitle) {
                        Text(verbatim: number).textSelection(.enabled)
                    }
                }
                if let start = document.validFrom {
                    LabeledContent(document.kind.startTitle, value: start.formatted(date: .long, time: .omitted))
                }
                if let end = document.validUntil {
                    LabeledContent(document.kind.endTitle, value: end.formatted(date: .long, time: .omitted))
                }
            }
        }
    }
}

/// A name and its number; tapping it calls.
private struct ContactRow: View {
    let contact: Contact

    var body: some View {
        let label = HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: contact.name ?? contact.phone)
                    .foregroundStyle(Color.ink)
                if contact.name != nil {
                    Text(verbatim: contact.phone)
                        .font(.subheadline)
                        .foregroundStyle(Color.inkMuted)
                }
            }
            Spacer(minLength: 12)
            Image(systemName: "phone.fill")
                .foregroundStyle(Color.brand)
        }
        if let url = contact.callURL {
            Link(destination: url) { label }
                .accessibilityHint(Text("Calls this number"))
                .contextMenu {
                    Button("Copy Number", systemImage: "doc.on.doc") {
                        UIPasteboard.general.string = contact.phone
                        Haptics.success()
                    }
                }
        } else {
            label
        }
    }
}
