//
//  Vehicle+Files.swift
//  motlo
//
//  Every file a car keeps, with its documents and its records, newest first.
//

import Foundation

extension Vehicle {
    /// Every file kept with its documents and records, newest first.
    var files: [Attachment] {
        let fromDocuments = (documents ?? []).flatMap { $0.attachments ?? [] }
        let fromRecords = (records ?? []).flatMap { $0.attachments ?? [] }
        return (fromDocuments + fromRecords).sorted { $0.createdAt > $1.createdAt }
    }
}
