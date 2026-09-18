//
//  DocumentScanner.swift
//  motlo
//
//  VisionKit's document camera, and turning what it or Files gives into a PDF.
//

import PDFKit
import SwiftUI
import UniformTypeIdentifiers
import VisionKit

/// Calls back with the scanned pages, or none when cancelled.
struct DocumentScanner: UIViewControllerRepresentable {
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
}
