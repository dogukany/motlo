//
//  DocumentDetail.swift
//  motlo
//
//  One document in full: what it is, how long is left, who issued it, its
//  number, period and premium, its note and files, which open in Quick Look
//  and are added in place. An insurance policy or an inspection is renewed
//  from here, which adds the next period; the periods before it are listed
//  under it. Edited and deleted from here too.
//

import SwiftData
import SwiftUI

struct DocumentDetail: View {
    let document: Document

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var sheet: Sheet?
    @State private var confirmingDelete = false
    @State private var failure: PersistenceFailure?

    private enum Sheet: Identifiable {
        case edit, renew
        var id: Self { self }
    }

    private var isInsurance: Bool { document.kind == .insurance }

    // Typed, so either way the words are looked up in the String Catalog.
    private var deleteTitle: LocalizedStringKey { isInsurance ? "Delete Policy" : "Delete Document" }
    private var numberTitle: LocalizedStringKey { isInsurance ? "Policy Number" : "Number" }
    private var endTitle: LocalizedStringKey { isInsurance ? "Ends" : "Valid Until" }

    var body: some View {
        List {
            Section { summary }
            details
            if let notes = document.notes {
                Section("Note") { Text(notes) }
            }
            AttachmentsSection(attachments: document.attachments, owner: .document(document))
            if document.isRenewable && !document.isRenewed {
                Section {
                    Button("Renew", systemImage: "arrow.triangle.2.circlepath") { sheet = .renew }
                } footer: {
                    Text("Adds the next period, starting the day this one ends. This one stays in the history.")
                }
            }
            if !document.earlierPeriods.isEmpty { history }
            Section {
                Button(deleteTitle, role: .destructive) { confirmingDelete = true }
            }
        }
        .navigationTitle(Text(verbatim: document.displayTitle))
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
        .confirmationDialog(isInsurance ? Text("Delete this policy?") : Text("Delete this document?"),
                            isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button(deleteTitle, role: .destructive, action: delete)
        } message: {
            if isInsurance {
                Text("Its files are deleted too. Its premium stays in the expenses.")
            } else {
                Text("Its files go with it.")
            }
        }
        .persistenceAlert($failure)
    }

    /// What it is, its name, and how long is left while it is current.
    private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            // What it is is the title until the owner names it.
            Group {
                if document.title?.nonEmpty != nil {
                    Label { Text(document.typeTitle) } icon: { Image(systemName: document.systemImage) }
                } else {
                    Image(systemName: document.systemImage)
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

            Text(verbatim: document.displayTitle)
                .font(.title2.weight(.semibold))

            if document.isRenewed {
                Text("Renewed")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            } else if let remaining = UpcomingItem.document(document).remaining(odometer: nil) {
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
            || document.validUntil != nil || document.premium != nil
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
                    LabeledContent("Starts", value: start.formatted(date: .long, time: .omitted))
                }
                if let end = document.validUntil {
                    LabeledContent(endTitle, value: end.formatted(date: .long, time: .omitted))
                }
                if let premium = document.premium {
                    LabeledContent("Premium") {
                        Text(verbatim: Money.format(premium.amountMinor, currency: premium.currencyCode)).figure()
                    }
                }
            }
        }
    }

    private var history: some View {
        Section("Earlier Periods") {
            ForEach(document.earlierPeriods, id: \.id) { period in
                NavigationLink {
                    DocumentDetail(document: period)
                } label: {
                    HStack {
                        Text(verbatim: [period.validFrom?.short, period.validUntil?.short]
                            .compactMap { $0 }.joined(separator: " – "))
                        Spacer(minLength: 8)
                        if let premium = period.premium {
                            Text(verbatim: Money.format(premium.amountMinor, currency: premium.currencyCode))
                                .foregroundStyle(.secondary)
                                .figure()
                        }
                    }
                    .lineLimit(1)
                }
            }
        }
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
