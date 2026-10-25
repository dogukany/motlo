//
//  Attachment+QuickLook.swift
//  motlo
//
//  A kept file written out under its own name, the way Quick Look opens it.
//

import Foundation
import UniformTypeIdentifiers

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
