//
//  DocumentImport.swift
//  motlo
//
//  Getting a document in: the document camera, the photo library or Files.
//  Scans become one PDF; a photo is kept as a photo; a PDF is kept as it is.
//

import MotloData
import MotloDomain
import PDFKit
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import VisionKit

/// Where a new document comes from.
enum DocumentSource: String, Identifiable {
    case scan, photos, files

    var id: String { rawValue }
}

/// A document on its way in, before the owner says what it is.
struct ImportedDocument: Identifiable {
    let id = UUID()
    let data: Data
    let isPDF: Bool
}

/// The menu that offers all three ways in.
struct AddDocumentMenu<Label: View>: View {
    @Binding var source: DocumentSource?
    @ViewBuilder var label: Label

    var body: some View {
        Menu {
            if VNDocumentCameraViewController.isSupported {
                Button("Scan", systemImage: "doc.viewfinder") { source = .scan }
            }
            Button("Choose Photo", systemImage: "photo") { source = .photos }
            Button("Import from Files", systemImage: "folder") { source = .files }
        } label: {
            label
        }
    }
}

extension View {
    /// Presents whichever picker `source` names and hands back what was chosen.
    func documentImporter(_ source: Binding<DocumentSource?>,
                          onImport: @escaping (ImportedDocument) -> Void) -> some View {
        modifier(DocumentImporter(source: source, onImport: onImport))
    }
}

private struct DocumentImporter: ViewModifier {
    @Binding var source: DocumentSource?
    let onImport: (ImportedDocument) -> Void
    @State private var photo: PhotosPickerItem?

    func body(content: Content) -> some View {
        content
            .fullScreenCover(isPresented: binding(for: .scan)) {
                DocumentScanner { images in
                    source = nil
                    if !images.isEmpty { onImport(ImportedDocument(data: Documents.pdf(from: images), isPDF: true)) }
                }
                .ignoresSafeArea()
            }
            .photosPicker(isPresented: binding(for: .photos), selection: $photo, matching: .images)
            .fileImporter(isPresented: binding(for: .files), allowedContentTypes: [.pdf, .image]) { result in
                source = nil
                guard let url = try? result.get(), let imported = Documents.read(url) else { return }
                onImport(imported)
            }
            .task(id: photo) {
                guard let photo else { return }
                self.photo = nil
                source = nil
                guard let data = try? await photo.loadTransferable(type: Data.self),
                      let jpeg = Documents.jpeg(from: data)
                else { return }
                onImport(ImportedDocument(data: jpeg, isPDF: false))
            }
    }

    private func binding(for wanted: DocumentSource) -> Binding<Bool> {
        Binding { source == wanted } set: { if !$0, source == wanted { source = nil } }
    }
}

/// Calls back with the scanned pages, or none when cancelled.
private struct DocumentScanner: UIViewControllerRepresentable {
    let onFinish: ([UIImage]) -> Void

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let onFinish: ([UIImage]) -> Void

        init(onFinish: @escaping ([UIImage]) -> Void) {
            self.onFinish = onFinish
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController,
                                          didFinishWith scan: VNDocumentCameraScan) {
            onFinish((0..<scan.pageCount).map(scan.imageOfPage))
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            onFinish([])
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController,
                                          didFailWithError error: any Error) {
            onFinish([])
        }
    }
}

/// Turning files into what motlo stores, and back into something to look at.
enum Documents {
    /// Scanned pages as one PDF.
    static func pdf(from images: [UIImage]) -> Data {
        let document = PDFDocument()
        for image in images {
            if let page = PDFPage(image: image, options: [.compressionQuality: 0.6]) {
                document.insert(page, at: document.pageCount)
            }
        }
        return document.dataRepresentation() ?? Data()
    }

    /// A photo at a size worth keeping: long edge 2000 points, JPEG.
    static func jpeg(from data: Data, maxEdge: CGFloat = 2_000) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let scale = min(1, maxEdge / max(image.size.width, image.size.height))
        guard scale < 1 else { return image.jpegData(compressionQuality: 0.8) }
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let resized = UIGraphicsImageRenderer(size: size).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return resized.jpegData(compressionQuality: 0.8)
    }

    /// A file from Files: a PDF as it is, anything else as a photo.
    static func read(_ url: URL) -> ImportedDocument? {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return nil }
        if UTType(filenameExtension: url.pathExtension)?.conforms(to: .pdf) == true {
            return ImportedDocument(data: data, isPDF: true)
        }
        return jpeg(from: data).map { ImportedDocument(data: $0, isPDF: false) }
    }

    /// The first page or the photo itself, and how many pages a PDF has.
    static func preview(_ data: Data?, isPDF: Bool, size: CGSize) -> (image: UIImage?, pages: Int) {
        guard let data else { return (nil, 0) }
        guard isPDF else { return (UIImage(data: data), 1) }
        guard let document = PDFDocument(data: data) else { return (nil, 0) }
        return (document.page(at: 0)?.thumbnail(of: size, for: .mediaBox), document.pageCount)
    }

    /// Quick Look needs a file on disk; it also shares from there.
    static func file(_ data: Data?, named name: String, extension ext: String) -> URL? {
        guard let data else { return nil }
        let safe = name.replacingOccurrences(of: "/", with: "-")
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(safe.isEmpty ? "document" : safe)
            .appendingPathExtension(ext)
        return (try? data.write(to: url)) == nil ? nil : url
    }
}

extension VehicleDocument {
    /// What the owner called it, or what kind of document it is.
    var displayTitle: String {
        if let title, !title.isEmpty { return title }
        return String(localized: kind.title)
    }

    func previewURL() -> URL? {
        Documents.file(data, named: displayTitle, extension: fileExtension)
    }
}
