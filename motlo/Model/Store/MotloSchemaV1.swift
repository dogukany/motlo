//
//  MotloSchemaV1.swift
//  motlo
//
//  The first version of the store's models. A later version goes next to it
//  in its own file, with a migration plan from this one.
//

import SwiftData

/// The schema motlo starts from. Until the first App Store release it is
/// edited in place: a development store from before simply starts again.
/// Before that release it is frozen, and CloudKit's development schema is
/// deployed to production; any change after it is a new `VersionedSchema`
/// with a migration stage from this one.
nonisolated enum MotloSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] {
        [Vehicle.self, VehicleRecord.self, Document.self, Reminder.self, Attachment.self]
    }
}
