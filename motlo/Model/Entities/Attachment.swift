import Foundation
import SwiftData
import UniformTypeIdentifiers

/// A file kept with exactly one record (a receipt) or one document (the
/// policy, the report), and deleted with it.
@Model
final class Attachment {
    var id: UUID = UUID()
    var name: String = ""
    var typeIdentifier: String = "public.data"
    @Attribute(.externalStorage) var data: Data?
    var createdAt: Date = Date.now

    @Relationship(deleteRule: .nullify)
    var record: VehicleRecord?
    @Relationship(deleteRule: .nullify)
    var document: Document?

    init(name: String, typeIdentifier: String, data: Data, owner: AttachmentOwner) {
        self.id = UUID()
        self.name = name
        self.typeIdentifier = typeIdentifier
        self.data = data
        self.createdAt = .now
        switch owner {
        case let .record(record): self.record = record
        case let .document(document): self.document = document
        }
    }
}

/// Makes "exactly one owner" the only thing that can be built.
enum AttachmentOwner {
    case record(VehicleRecord)
    case document(Document)

    var vehicle: Vehicle? {
        switch self {
        case let .record(record): record.vehicle
        case let .document(document): document.vehicle
        }
    }
}

extension Attachment {
    var contentType: UTType { UTType(typeIdentifier) ?? .data }

    /// Written out under its own name, for Quick Look and sharing.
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
