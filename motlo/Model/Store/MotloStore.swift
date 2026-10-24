//
//  MotloStore.swift
//  motlo
//
//  The app's single store, in the app's own container and synced through the
//  owner's private iCloud database:
//
//    Vehicle         the car
//    VehicleRecord   something that happened: fuel, a service, an inspection,
//                    a premium paid, a reading; its cost optional
//    Document        a paper and its validity: registration, an insurance
//                    policy or an inspection for one period, anything else
//    Reminder        something to do by a date or a reading: a service, a tax
//    Trip            a journey: from where to where, when, and what happened on it
//    Attachment      a photo, PDF or scan kept with a record or a document
//
//  Models follow CloudKit's rules: every attribute has a default or is
//  optional, every relationship is optional with an inverse and an explicit
//  delete rule, there are no unique constraints, and enums are stored as raw
//  strings with typed accessors. Rules the store cannot hold (a record's
//  links belong to its vehicle, one registration per vehicle…) are checked in
//  `DomainRules` before saving.
//

import Foundation
import SwiftData

/// The schema motlo starts from. Until the first App Store release it is
/// edited in place: a development store from before simply starts again.
/// Before that release it is frozen, and CloudKit's development schema is
/// deployed to production; any change after it is a new `VersionedSchema`
/// with a migration stage from this one.
nonisolated enum MotloSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] {
        [Vehicle.self, VehicleRecord.self, Document.self, Reminder.self, Trip.self, Attachment.self]
    }
}

enum MotloStore {
    static let cloudKitContainer = "iCloud.com.motlo.app"

    /// Whether the store syncs, and if not, why.
    enum Sync: Equatable {
        case iCloud
        /// Kept on this device only; the reason, for a debug build to show.
        case unavailable(reason: String)
    }

    struct Opened {
        let container: ModelContainer
        let sync: Sync
    }

    /// Opens the store with iCloud sync. If sync cannot be set up, the same file
    /// opens without it, so nothing is lost or split, and the app says sync is
    /// off. Throws only when the store cannot be opened at all.
    static func open() throws -> Opened {
        let schema = Schema(versionedSchema: MotloSchemaV1.self)
        do {
            return Opened(container: try container(schema, cloudKit: .private(cloudKitContainer)), sync: .iCloud)
        } catch {
            let reason = String(describing: error)
            return Opened(container: try container(schema, cloudKit: .none), sync: .unavailable(reason: reason))
        }
    }

    private static func container(_ schema: Schema,
                                  cloudKit: ModelConfiguration.CloudKitDatabase) throws -> ModelContainer {
        let configuration = ModelConfiguration(schema: schema, cloudKitDatabase: cloudKit)
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}
