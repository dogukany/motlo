//
//  DocumentScanner.swift
//  motlo
//
//  Adding a document: VisionKit's document camera or Files, kept as a PDF.
//

import PDFKit
import SwiftUI
import UniformTypeIdentifiers
import VisionKit

/// Where a new document comes from.
enum DocumentSource {
    case camera, files
}

/// Scan or import; `documentPicker` presents the choice.
struct AddDocumentMenu: View {
    @Binding var source: DocumentSource?

    var body: some View {
        Menu {
            if VNDocumentCameraViewController.isSupported {
                Button("Scan", systemImage: "doc.viewfinder") { source = .camera }
            }
            Button("Import from Files", systemImage: "folder") { source = .files }
        } label: {
            Label("Add Document", systemImage: "plus")
        }
    }
}

extension View {
    /// Presents the camera or Files for `source` and hands back the document as a PDF.
    func documentPicker(_ source: Binding<DocumentSource?>, onPick: @escaping (Data) -> Void) -> some View {
        fullScreenCover(isPresented: source.is(.camera)) {
            DocumentScanner { images in
                source.wrappedValue = nil
                if !images.isEmpty { onPick(PDF.make(from: images)) }
            }
            .ignoresSafeArea()
        }
        .fileImporter(isPresented: source.is(.files), allowedContentTypes: [.pdf, .image]) { result in
            guard let url = try? result.get(), let data = PDF.read(url) else { return }
            onPick(data)
        }
    }
}

private extension Binding where Value == DocumentSource? {
    func `is`(_ source: DocumentSource) -> Binding<Bool> {
        Binding<Bool> { wrappedValue == source } set: { if !$0 { wrappedValue = nil } }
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

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            onFinish((0..<scan.pageCount).map(scan.imageOfPage))
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            onFinish([])
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: any Error) {
            onFinish([])
        }
    }
}

enum PDF {
    /// Scanned pages as one PDF, compressed.
    static func make(from images: [UIImage]) -> Data {
        let document = PDFDocument()
        for image in images {
            if let page = PDFPage(image: image, options: [.compressionQuality: 0.6]) {
                document.insert(page, at: document.pageCount)
            }
        }
        return document.dataRepresentation() ?? Data()
    }

    /// A PDF from Files as it is; an image becomes a one-page PDF.
    static func read(_ url: URL) -> Data? {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return nil }
        if UTType(filenameExtension: url.pathExtension)?.conforms(to: .pdf) == true { return data }
        return UIImage(data: data).map { make(from: [$0]) }
    }

    /// The first page as an image, and how many pages there are.
    static func summary(_ data: Data?, thumbnail size: CGSize) -> (thumbnail: UIImage?, pages: Int) {
        guard let data, let document = PDFDocument(data: data) else { return (nil, 0) }
        return (document.page(at: 0)?.thumbnail(of: size, for: .mediaBox), document.pageCount)
    }

    /// QuickLook and sharing need a file; the PDF is written to a temporary one.
    static func file(_ data: Data?, named name: String) -> URL? {
        guard let data else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name).appendingPathExtension("pdf")
        return (try? data.write(to: url)) == nil ? nil : url
    }
}
