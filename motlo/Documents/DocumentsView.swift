//
//  DocumentsView.swift
//  motlo
//
//  The selected car's papers: its current policies, then every file kept with
//  its records (a policy document, a receipt, an inspection report), newest
//  first, each under what it is kept with. A file opens in Quick Look; it is
//  added from its policy or expense. With more than one car, the car button
//  switches.
//

import QuickLook
import SwiftData
import SwiftUI

struct DocumentsView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage("selectedVehicleID") private var selectedVehicleID = ""

    var body: some View {
        NavigationStack {
            if let vehicle = vehicles.selected(selectedVehicleID) {
                VehicleDocuments(vehicle: vehicle)
                    .id(vehicle.id)
                    .navigationTitle("Documents")
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            AddMenu(vehicle: vehicle) { Label("Add", systemImage: "plus") }
                        }
                        if vehicles.count > 1 {
                            ToolbarItem(placement: .topBarLeading) {
                                VehicleMenu(vehicles: vehicles, current: vehicle, selectedVehicleID: $selectedVehicleID)
                            }
                        }
                    }
            } else {
                ContentUnavailableView("No vehicle yet", systemImage: "car",
                                       description: Text("Add your car in the Garage first."))
                    .navigationTitle("Documents")
            }
        }
    }
}

private struct VehicleDocuments: View {
    let vehicle: Vehicle

    @Environment(\.modelContext) private var context
    @State private var preview: URL?

    var body: some View {
        let policies = vehicle.currentPolicies
        let files = vehicle.files

        Group {
            if policies.isEmpty && files.isEmpty {
                ContentUnavailableView {
                    Label("No documents yet", systemImage: "doc.text")
                } description: {
                    Text("Your policies, and the files you keep with them and with your expenses, appear here.")
                }
            } else {
                List {
                    if !policies.isEmpty {
                        Section("Policies") {
                            ForEach(policies) { policy in
                                NavigationLink(value: policy) { PolicyRow(policy: policy) }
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
                                        Button("Delete", systemImage: "trash", role: .destructive) {
                                            context.delete(file)
                                            try? context.save()
                                        }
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
        .navigationDestination(for: Policy.self) { PolicyDetail(policy: $0) }
    }
}

/// A file: what kind it is, its name, and what it is kept with and since when.
private struct FileRow: View {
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
        if let policy = attachment.policy { return policy.title }
        if let expense = attachment.expense {
            return expense.notes ?? expense.policy?.title ?? String(localized: expense.category.title)
        }
        return nil
    }
}

extension Vehicle {
    /// Every file kept with its policies and expenses, newest first.
    var files: [Attachment] {
        let fromPolicies = (policies ?? []).flatMap { $0.attachments ?? [] }
        let fromExpenses = (expenses ?? []).flatMap { $0.attachments ?? [] }
        return (fromPolicies + fromExpenses).sorted { $0.createdAt > $1.createdAt }
    }
}
