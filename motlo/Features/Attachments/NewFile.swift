//
//  NewFile.swift
//  motlo
//
//  A file picked, scanned or imported, held until it is kept as an `Attachment`.
//

import Foundation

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
