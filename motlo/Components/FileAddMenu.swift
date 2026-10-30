import PDFKit
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import VisionKit

/// "Add File": a scan, Photos or Files.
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
            Task { hand(await loadPhotos(items), of: items.count) }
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

    private static func read(_ url: URL) -> NewFile? {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        // Not read into memory at all when it is too large.
        if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > NewFile.maxByteCount {
            return nil
        }
        guard let data = try? Data(contentsOf: url) else { return nil }
        let type = UTType(filenameExtension: url.pathExtension) ?? .data
        let name = url.deletingPathExtension().lastPathComponent
        // A PDF is kept as it is: compressing it again would lose its text.
        return type.conforms(to: .image)
            ? NewFile(photo: data, name: name, typeIdentifier: type.identifier)
            : NewFile(name: name, typeIdentifier: type.identifier, data: data)
    }
}

/// Off the main thread: shrinking a large photo takes a moment. Outside the
/// menu, whose generic label would tie it to the main actor.
@concurrent private func loadPhotos(_ items: [PhotosPickerItem]) async -> [NewFile] {
    var files: [NewFile] = []
    for item in items {
        guard let data = try? await item.loadTransferable(type: Data.self) else { continue }
        let type = item.supportedContentTypes.first ?? .jpeg
        if let file = NewFile(photo: data, name: String(localized: "Photo"), typeIdentifier: type.identifier) {
            files.append(file)
        }
    }
    return files
}

extension FileAddMenu where MenuLabel == Label<Text, Image> {
    init(onAdd: @escaping ([NewFile]) -> Void) {
        self.init(onAdd: onAdd) { Label("Add File", systemImage: "plus") }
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
                // Shrunk like a photo: a full-size page is about 5 MB in the PDF.
                let image = scan.imageOfPage(at: index)
                let fit = min(1, CGFloat(NewFile.maxPixels) / max(image.size.width, image.size.height))
                let small = image.preparingThumbnail(of: CGSize(width: image.size.width * fit,
                                                                height: image.size.height * fit)) ?? image
                if let page = PDFPage(image: small, options: [.compressionQuality: NewFile.jpegQuality]) {
                    pdf.insert(page, at: pdf.pageCount)
                }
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
