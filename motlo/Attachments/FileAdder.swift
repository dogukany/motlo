//
//  FileAdder.swift
//  motlo
//
//  The ways a file reaches a record: scanned with the camera into a PDF,
//  picked from Photos, or taken from Files, up to a size that syncs well.
//  Whatever comes in is handed over as data with a name and a type, and is
//  kept in the store, which syncs through the owner's private iCloud; a file
//  that cannot be read or is too large is turned away with a message. And the
//  way a kept file opens again: written out for Quick Look.
//

import PDFKit
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import VisionKit

/// A file on its way into a record.
struct NewFile: Identifiable {
    /// The largest file motlo keeps: a multi-page scan or a large photo fits.
    static let maxByteCount = 20_000_000

    let id = UUID()
    let name: String
    let typeIdentifier: String
    let data: Data

    /// Nil when it is too large to keep.
    init?(name: String, typeIdentifier: String, data: Data) {
        guard data.count <= Self.maxByteCount else { return nil }
        self.name = name
        self.typeIdentifier = typeIdentifier
        self.data = data
    }
}

/// A menu offering a scan, Photos and Files, under any label.
struct FileAddMenu<MenuLabel: View>: View {
    let onAdd: ([NewFile]) -> Void
    @ViewBuilder let label: MenuLabel

    @State private var pickingPhotos = false
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var importing = false
    @State private var scanning = false
    /// Something picked could not be read, or was too large.
    @State private var failed = false

    var body: some View {
        Menu {
            if VNDocumentCameraViewController.isSupported {
                Button("Scan", systemImage: "doc.viewfinder") { scanning = true }
            }
            Button("Photos", systemImage: "photo.on.rectangle") { pickingPhotos = true }
            Button("Files", systemImage: "folder") { importing = true }
        } label: {
            label
        }
        .photosPicker(isPresented: $pickingPhotos, selection: $photoItems, matching: .images)
        .onChange(of: photoItems) {
            guard !photoItems.isEmpty else { return }
            let items = photoItems
            photoItems = []
            Task { hand(await Self.load(items), of: items.count) }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.pdf, .image],
                      allowsMultipleSelection: true) { result in
            switch result {
            case let .success(urls): hand(urls.compactMap(Self.read), of: urls.count)
            case .failure: failed = true
            }
        }
        .fullScreenCover(isPresented: $scanning) {
            DocumentScanner { data in
                scanning = false
                guard let data else { return }
                hand([NewFile(name: String(localized: "Scan"), typeIdentifier: UTType.pdf.identifier, data: data)]
                    .compactMap { $0 }, of: 1)
            }
            .ignoresSafeArea()
        }
        .alert("Couldn't add the file", isPresented: $failed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Photos and PDFs up to \(Self.limit) can be added.")
        }
    }

    private static var limit: String {
        ByteCountFormatter.string(fromByteCount: Int64(NewFile.maxByteCount), countStyle: .file)
    }

    /// Hands over what could be read, and says so when some of the `count` could not.
    private func hand(_ files: [NewFile], of count: Int) {
        if !files.isEmpty { onAdd(files) }
        if files.count < count { failed = true }
    }

    private static func load(_ items: [PhotosPickerItem]) async -> [NewFile] {
        var files: [NewFile] = []
        for item in items {
            guard let data = try? await item.loadTransferable(type: Data.self) else { continue }
            let type = item.supportedContentTypes.first ?? .jpeg
            if let file = NewFile(name: String(localized: "Photo"), typeIdentifier: type.identifier, data: data) {
                files.append(file)
            }
        }
        return files
    }

    private static func read(_ url: URL) -> NewFile? {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        // Not read into memory at all when it is too large.
        if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > NewFile.maxByteCount {
            return nil
        }
        guard let data = try? Data(contentsOf: url) else { return nil }
        let type = UTType(filenameExtension: url.pathExtension) ?? .data
        return NewFile(name: url.deletingPathExtension().lastPathComponent, typeIdentifier: type.identifier, data: data)
    }
}

/// The system's document camera, its pages gathered into one PDF.
private struct DocumentScanner: UIViewControllerRepresentable {
    let onFinish: (Data?) -> Void

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let onFinish: (Data?) -> Void

        init(onFinish: @escaping (Data?) -> Void) {
            self.onFinish = onFinish
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController,
                                          didFinishWith scan: VNDocumentCameraScan) {
            let pdf = PDFDocument()
            for index in 0..<scan.pageCount {
                if let page = PDFPage(image: scan.imageOfPage(at: index)) { pdf.insert(page, at: pdf.pageCount) }
            }
            onFinish(pdf.dataRepresentation())
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            onFinish(nil)
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
            onFinish(nil)
        }
    }
}

extension Attachment {
    /// The file written out under its own name, for Quick Look and sharing.
    func temporaryURL() -> URL? {
        guard let data else { return nil }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(id.uuidString, isDirectory: true)
        let fileName = contentType.preferredFilenameExtension.map { "\(name).\($0)" } ?? name
        let url = folder.appendingPathComponent(fileName.isEmpty ? id.uuidString : fileName)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }
}
