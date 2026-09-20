//
//  DocumentsView.swift
//  motlo
//
//  The selected vehicle's papers: registration, policies, reports and invoices,
//  scanned or imported, each kept with the vehicle and, when it came in with
//  one, with its record.
//

import MotloData
import MotloDomain
import QuickLook
import SwiftData
import SwiftUI

struct DocumentsView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage("selectedVehicleID") private var selectedVehicleID = ""

    var body: some View {
        NavigationStack {
            if let vehicle = vehicles.selected(selectedVehicleID) {
                DocumentLibrary(vehicle: vehicle)
                    .id(vehicle.id)
                    .navigationTitle("Documents")
                    .toolbarTitleMenu {
                        VehicleSwitcher(vehicles: vehicles, current: vehicle, selectedVehicleID: $selectedVehicleID)
                    }
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            VehicleMenuButton(vehicles: vehicles, current: vehicle,
                                              selectedVehicleID: $selectedVehicleID)
                        }
                    }
            } else {
                NoVehicle()
                    .navigationTitle("Documents")
            }
        }
    }
}

private struct DocumentLibrary: View {
    let vehicle: Vehicle

    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var source: DocumentSource?
    @State private var pending: ImportedDocument?
    @State private var editing: VehicleDocument?
    @State private var preview: URL?
    @State private var search = ""

    var body: some View {
        Group {
            if (vehicle.documents ?? []).isEmpty {
                ContentUnavailableView {
                    Label("No documents yet", systemImage: "folder")
                } description: {
                    Text("Keep the registration, policies and invoices with the car, so they are with you when you need them.")
                } actions: {
                    AddDocumentMenu(source: $source) {
                        Text("Add Document")
                    }
                    .buttonStyle(.borderedProminent)
                }
            } else {
                list
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                AddDocumentMenu(source: $source) {
                    Label("Add Document", systemImage: "plus")
                }
            }
        }
        .documentImporter($source) { pending = $0 }
        .sheet(item: $pending) { DocumentEditor(vehicle: vehicle, imported: $0) }
        .sheet(item: $editing) { DocumentEditor(vehicle: vehicle, document: $0) }
        .quickLookPreview($preview)
    }

    private var list: some View {
        List {
            ForEach(sections, id: \.kind) { section in
                Section(String(localized: section.kind.title)) {
                    ForEach(section.documents) { document in
                        Button { preview = document.previewURL() } label: {
                            DocumentRow(title: document.displayTitle, data: document.data,
                                        isPDF: document.isPDF, detail: detail(of: document))
                        }
                        .foregroundStyle(.primary)
                        .swipeActions(edge: .trailing) {
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                context.delete(document)
                            }
                            Button("Edit", systemImage: "pencil") { editing = document }
                                .tint(.gray)
                        }
                    }
                }
            }
        }
        .animation(reduceMotion ? nil : .default, value: (vehicle.documents ?? []).count)
        .searchable(text: $search, prompt: Text("Search documents"))
        .overlay {
            if !search.isEmpty, sections.isEmpty {
                ContentUnavailableView.search(text: search)
            }
        }
    }

    /// By kind, in the order the kinds are declared; newest first inside each.
    private var sections: [(kind: DocumentKind, documents: [VehicleDocument])] {
        let matching = (vehicle.documents ?? []).filter { document in
            guard !search.isEmpty else { return true }
            return document.displayTitle.localizedCaseInsensitiveContains(search)
                || String(localized: document.kind.title).localizedCaseInsensitiveContains(search)
        }
        return DocumentKind.allCases.compactMap { kind in
            let documents = matching.filter { $0.kind == kind }.sorted { $0.createdAt > $1.createdAt }
            return documents.isEmpty ? nil : (kind, documents)
        }
    }

    private func detail(of document: VehicleDocument) -> String {
        [document.record?.title, document.createdAt.short].compactMap { $0 }.joined(separator: " · ")
    }
}

/// A document in a list: its first page, what it is called, and what it belongs to.
struct DocumentRow: View {
    let title: String
    let data: Data?
    let isPDF: Bool
    var detail: String?

    @State private var preview: (image: UIImage?, pages: Int) = (nil, 0)

    var body: some View {
        HStack(spacing: 14) {
            Thumbnail(image: preview.image)
                .frame(width: 40, height: 52)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body)
                Text(detail ?? pageCount)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .lineLimit(1)
        .task(id: data) {
            preview = Documents.preview(data, isPDF: isPDF, size: CGSize(width: 120, height: 156))
        }
        .accessibilityElement(children: .combine)
    }

    private var pageCount: String {
        isPDF ? String(localized: "\(preview.pages) pages") : String(localized: "Photo")
    }
}

private struct Thumbnail: View {
    let image: UIImage?

    var body: some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(Color(.tertiarySystemFill))
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .clipShape(.rect(cornerRadius: 6, style: .continuous))
                } else {
                    Image(systemName: "doc")
                        .foregroundStyle(.secondary)
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(Color(.separator), lineWidth: 0.5)
            }
            .accessibilityHidden(true)
    }
}

/// Naming a document as it comes in, and renaming one later.
private struct DocumentEditor: View {
    let vehicle: Vehicle
    var imported: ImportedDocument?
    var document: VehicleDocument?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var kind = DocumentKind.registration
    @State private var title = ""
    @State private var record: VehicleRecord?
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Type", selection: $kind) {
                        ForEach(DocumentKind.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    TextField("Name", text: $title, prompt: Text(kind.title))
                }
                Section {
                    Picker("Belongs to", selection: $record) {
                        Text("The vehicle").tag(VehicleRecord?.none)
                        ForEach(vehicle.sortedRecords.prefix(20)) { candidate in
                            Text("\(candidate.title) · \(candidate.date.short)").tag(Optional(candidate))
                        }
                    }
                } footer: {
                    Text("A document can be filed with one of the vehicle's records, such as the invoice for a service.")
                }
            }
            .navigationTitle(document == nil ? "Save Document" : "Document")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save) }
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        guard let document else { return }
        kind = document.kind
        title = document.title ?? ""
        record = document.record
    }

    private func save() {
        let target: VehicleDocument
        if let document {
            target = document
        } else if let imported {
            target = VehicleDocument(kindRaw: kind.rawValue, data: imported.data, vehicle: vehicle)
            target.contentTypeRaw = imported.isPDF ? "pdf" : "jpeg"
            context.insert(target)
        } else {
            return dismiss()
        }
        target.kind = kind
        target.title = title.trimmed.nilIfEmpty
        target.record = record
        dismiss()
    }
}

/// Shown on the tabs that need a vehicle before they can show anything.
struct NoVehicle: View {
    var body: some View {
        ContentUnavailableView("No vehicle yet", systemImage: "car",
                               description: Text("Add your vehicle in the Garage first."))
    }
}
