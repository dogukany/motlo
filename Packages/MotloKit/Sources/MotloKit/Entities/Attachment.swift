import Foundation
import SwiftData
import UniformTypeIdentifiers

extension MotloSchemaV1 {
    /// A file kept with exactly one record (a receipt) or one document (the
    /// policy, the report), and deleted with it.
    @Model
    public final class Attachment {
        public var id: UUID = UUID()
        public var name: String = ""
        public var typeIdentifier: String = "public.data"
        @Attribute(.externalStorage) public var data: Data?
        public var createdAt: Date = Date.now

        @Relationship(deleteRule: .nullify)
        public var record: VehicleRecord?
        @Relationship(deleteRule: .nullify)
        public var document: Document?

        public init(name: String, typeIdentifier: String, data: Data, owner: AttachmentOwner) {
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
}

public typealias Attachment = MotloSchemaV1.Attachment

/// Makes "exactly one owner" the only thing that can be built.
public enum AttachmentOwner {
    case record(VehicleRecord)
    case document(Document)

    public var vehicle: Vehicle? {
        switch self {
        case let .record(record): record.vehicle
        case let .document(document): document.vehicle
        }
    }
}

extension Attachment {
    /// Written out under its own name, for Quick Look and sharing.
    public func temporaryURL() -> URL? {
        guard let data else { return nil }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(id.uuidString, isDirectory: true)
        let fileName = UTType(typeIdentifier)?.preferredFilenameExtension.map { "\(name).\($0)" } ?? name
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
