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
import VisionKit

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
    @State private var scanning = false
    @State private var importing = false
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
                    addMenu.buttonStyle(.borderedProminent)
                }
            } else {
                List {
                    ForEach(DocumentKind.allCases, id: \.self) { kind in
                        let ofKind = documents.filter { $0.kind == kind }
                        if !ofKind.isEmpty {
                            Section(String(localized: kind.title)) {
                                ForEach(ofKind) { document in
                                    Button { preview = document.previewURL() } label: { DocumentRow(document: document) }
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
            ToolbarItem(placement: .topBarTrailing) { addMenu }
        }
        .fullScreenCover(isPresented: $scanning) {
            DocumentScanner { images in
                scanning = false
                if !images.isEmpty { pending = PendingDocument(data: PDF.make(from: images)) }
            }
            .ignoresSafeArea()
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.pdf, .image]) { result in
            guard let url = try? result.get(), let data = PDF.read(url) else { return }
            pending = PendingDocument(data: data)
        }
        .sheet(item: $pending) { SaveDocumentForm(vehicle: vehicle, data: $0.data) }
        .quickLookPreview($preview)
    }

    private var addMenu: some View {
        Menu {
            if VNDocumentCameraViewController.isSupported {
                Button("Scan", systemImage: "doc.viewfinder") { scanning = true }
            }
            Button("Import from Files", systemImage: "folder") { importing = true }
        } label: {
            Label("Add Document", systemImage: "plus")
        }
    }
}

private struct PendingDocument: Identifiable {
    let id = UUID()
    let data: Data
}

private struct DocumentRow: View {
    let document: VehicleDocument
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
                // The section already names the kind; the row says which one it is.
                Text(document.record?.title ?? document.createdAt.formatted(date: .long, time: .omitted))
                    .font(.body.weight(.semibold))
                Text("\(pageCount) pages")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .task(id: document.persistentModelID) {
            guard let data = document.data, let pdf = PDFDocument(data: data) else { return }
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
    /// QuickLook needs a file; the PDF is written to a temporary one.
    func previewURL() -> URL? {
        guard let data else { return nil }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(String(localized: kind.title))
            .appendingPathExtension("pdf")
        return (try? data.write(to: url)) == nil ? nil : url
    }
}
