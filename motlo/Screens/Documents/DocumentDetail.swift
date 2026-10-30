import SwiftUI

struct DocumentDetail: View {
    let document: Document

    @Environment(\.dismiss) private var dismiss
    @Environment(AppRouter.self) private var router
    @State private var deleting: Document?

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
            if !document.sortedContacts.isEmpty {
                Section("Contacts") {
                    ForEach(document.sortedContacts) { contact in
                        ContactRow(contact: contact)
                    }
                }
            }
            if let notes = document.notes {
                Section("Note") { Text(notes) }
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
        .scrollContentBackground(.hidden)
        .background(Color.canvas)
        .navigationTitle(Text(verbatim: document.displayTitle))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { router.sheet = .editingDocument(document) }
            }
        }
        .confirmsDelete($deleting) { dismiss() }
    }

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
