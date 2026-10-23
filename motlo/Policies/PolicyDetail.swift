//
//  PolicyDetail.swift
//  motlo
//
//  One policy in full: how long is left, who it is with, its number, period
//  and premium, its note and files. Renewed from here, which adds the next
//  period; the periods before it are listed under it. Edited and deleted from
//  here too.
//

import SwiftData
import SwiftUI

struct PolicyDetail: View {
    let policy: Policy

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var sheet: Sheet?
    @State private var confirmingDelete = false

    private enum Sheet: Identifiable {
        case edit, renew
        var id: Self { self }
    }

    var body: some View {
        List {
            Section { summary }
            details
            if let notes = policy.notes {
                Section("Note") { Text(notes) }
            }
            AttachmentsSection(attachments: policy.attachments) { $0.policy = policy }
            if !policy.isRenewed {
                Section {
                    Button("Renew", systemImage: "arrow.triangle.2.circlepath") { sheet = .renew }
                } footer: {
                    Text("Adds the next period, starting the day this one ends. This one stays in the history.")
                }
            }
            if !earlier.isEmpty { history }
            Section {
                Button("Delete Policy", role: .destructive) { confirmingDelete = true }
            }
        }
        .navigationTitle(Text(verbatim: policy.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { sheet = .edit }
            }
        }
        .sheet(item: $sheet) { sheet in
            if let vehicle = policy.vehicle {
                PolicyEditor(vehicle: vehicle, policy: policy, mode: sheet == .edit ? .edit : .renew)
            }
        }
        .confirmationDialog("Delete this policy?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete Policy", role: .destructive) {
                context.delete(policy)
                try? context.save()
                dismiss()
            }
        } message: {
            Text("Its files are deleted too. Its premium stays in the expenses.")
        }
    }

    /// Its coverage, its name, and how long is left while it is current.
    private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            // The kind is the title until the owner names it.
            Group {
                if policy.name?.nonEmpty != nil {
                    Label {
                        Text(policy.coverage.title)
                    } icon: {
                        Image(systemName: policy.coverage.systemImage)
                    }
                } else {
                    Image(systemName: policy.coverage.systemImage)
                }
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

            Text(verbatim: policy.title)
                .font(.title2.weight(.semibold))

            if policy.isRenewed {
                Text("Renewed")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            } else if let remaining = UpcomingItem.policy(policy).remaining(odometer: nil) {
                Label {
                    Text(verbatim: remaining.text)
                } icon: {
                    Image(systemName: policy.remindsBeforeEnd ? "bell.fill" : "bell.slash")
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(remaining.status.style)
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }

    private var details: some View {
        Section {
            if let insurer = policy.insurer {
                LabeledContent("Insurer") { Text(verbatim: insurer) }
            }
            if let number = policy.policyNumber {
                LabeledContent("Policy Number") { Text(verbatim: number).textSelection(.enabled) }
            }
            LabeledContent("Starts", value: policy.startDate.formatted(date: .long, time: .omitted))
            LabeledContent("Ends", value: policy.endDate.formatted(date: .long, time: .omitted))
            if let premium = policy.premiumMinor {
                LabeledContent("Premium") {
                    Text(verbatim: Money.format(premium, currency: policy.vehicle?.currencyCode ?? "")).figure()
                }
            }
        }
    }

    /// The periods of the same cover before this one, latest first.
    private var earlier: [Policy] {
        (policy.vehicle?.policies ?? [])
            .filter { $0.coverageRaw == policy.coverageRaw && $0.startDate < policy.startDate }
            .sorted { $0.startDate > $1.startDate }
    }

    private var history: some View {
        Section("Earlier Periods") {
            ForEach(earlier) { period in
                NavigationLink {
                    PolicyDetail(policy: period)
                } label: {
                    HStack {
                        Text(verbatim: "\(period.startDate.short) – \(period.endDate.short)")
                        Spacer(minLength: 8)
                        if let premium = period.premiumMinor {
                            Text(verbatim: Money.format(premium, currency: period.vehicle?.currencyCode ?? ""))
                                .foregroundStyle(.secondary)
                                .figure()
                        }
                    }
                    .lineLimit(1)
                }
            }
        }
    }
}
