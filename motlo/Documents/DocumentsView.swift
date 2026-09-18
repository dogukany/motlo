//
//  DocumentsView.swift
//  motlo
//
//  The selected vehicle's documents, by kind. They are scanned with the camera
//  or imported from Files and kept as PDFs.
//

import MotloData
import MotloDomain
import PDFKit
import QuickLook
import SwiftData
import SwiftUI

struct DocumentsView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage("selectedVehicleID") private var selectedVehicleID = ""

    var body: some View {
        NavigationStack {
            if let vehicle = vehicles.selected(selectedVehicleID) {
                DocumentList(vehicle: vehicle)
                    .navigationTitle(vehicle.displayName)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbarTitleMenu {
                        VehicleSwitcher(vehicles: vehicles, current: vehicle, selectedVehicleID: $selectedVehicleID)
                    }
            } else {
                ContentUnavailableView("No vehicle yet", systemImage: "car",
                                       description: Text("Add your vehicle in the Garage first."))
            }
        }
    }
}

private struct DocumentList: View {
    let vehicle: Vehicle
    @Environment(\.modelContext) private var context
    @Query private var documents: [VehicleDocument]
    @State private var source: DocumentSource?
    @State private var pending: PendingDocument?
    @State private var preview: URL?

    init(vehicle: Vehicle) {
        self.vehicle = vehicle
        let id = vehicle.id
        _documents = Query(filter: #Predicate<VehicleDocument> { $0.vehicle?.id == id },
                           sort: \.createdAt, order: .reverse)
    }

    var body: some View {
        Group {
            if documents.isEmpty {
                ContentUnavailableView {
                    Label("No documents yet", systemImage: "doc.text")
                } description: {
                    Text("Scan the registration certificate, policies and invoices to keep them with the car.")
                } actions: {
                    AddDocumentMenu(source: $source).buttonStyle(.borderedProminent)
                }
            } else {
                List {
                    ForEach(DocumentKind.allCases, id: \.self) { kind in
                        let ofKind = documents.filter { $0.kind == kind }
                        if !ofKind.isEmpty {
                            Section(String(localized: kind.title)) {
                                ForEach(ofKind) { document in
                                    Button { preview = document.previewURL() } label: {
                                        // The section already names the kind; the row says which one it is.
                                        DocumentRow(title: document.record?.title
                                                        ?? document.createdAt.formatted(date: .long, time: .omitted),
                                                    data: document.data)
                                    }
                                        .foregroundStyle(.primary)
                                        .swipeActions {
                                            Button("Delete", systemImage: "trash", role: .destructive) { context.delete(document) }
                                        }
                                }
                            }
                        }
                    }
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { AddDocumentMenu(source: $source) }
        }
        .documentPicker($source) { pending = PendingDocument(data: $0) }
        .sheet(item: $pending) { SaveDocumentForm(vehicle: vehicle, data: $0.data) }
        .quickLookPreview($preview)
    }
}

private struct PendingDocument: Identifiable {
    let id = UUID()
    let data: Data
}

/// A PDF's first page, what it is and how many pages it has.
struct DocumentRow: View {
    let title: String
    let data: Data?
    @State private var thumbnail: UIImage?
    @State private var pageCount = 0

    var body: some View {
        HStack(spacing: 14) {
            Group {
                if let thumbnail {
                    Image(uiImage: thumbnail).resizable().scaledToFill()
                } else {
                    Color(.tertiarySystemFill)
                }
            }
            .frame(width: 44, height: 58)
            .clipShape(.rect(cornerRadius: 6))
            .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(.separator) }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.body.weight(.semibold))
                Text("\(pageCount) pages")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .task(id: data) {
            guard let data, let pdf = PDFDocument(data: data) else { return }
            pageCount = pdf.pageCount
            thumbnail = pdf.page(at: 0)?.thumbnail(of: CGSize(width: 88, height: 116), for: .mediaBox)
        }
    }
}

private struct SaveDocumentForm: View {
    let vehicle: Vehicle
    let data: Data
    @Environment(\.dismiss) private var dismiss
    @State private var kind = DocumentKind.registration

    var body: some View {
        NavigationStack {
            Form {
                Picker("Type", selection: $kind) {
                    ForEach(DocumentKind.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }
            .navigationTitle("Save Document")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        _ = VehicleDocument(kind: kind, data: data, vehicle: vehicle)
                        dismiss()
                    }
                }
            }
        }
    }
}

extension VehicleDocument {
    func previewURL() -> URL? {
        PDF.file(data, named: String(localized: kind.title))
    }
}
