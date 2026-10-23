//
//  MotloStore.swift
//  motlo
//
//  The app's single store, kept in the App Group and synced through the
//  owner's private iCloud database:
//
//    Vehicle           the car
//    Expense           something paid for it
//    VehicleDocument   its paperwork: a policy, an inspection, a tax, with a reminder before it ends
//    DocumentFile      a photo, PDF or scan kept with a document
//
//  The schema is versioned from the start. Any change to a model once there is
//  data worth keeping becomes a new `VersionedSchema` with a stage in
//  `MotloMigrationPlan`, never an edit to V1. CloudKit's development schema
//  must be deployed to production before a release.
//
//  Models follow CloudKit's rules: every attribute has a default or is
//  optional, every relationship is optional and has an inverse, there are no
//  unique constraints, and enums are stored as raw strings with typed accessors.
//

import Foundation
import SwiftData

nonisolated enum MotloSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] {
        [Vehicle.self, Expense.self, VehicleDocument.self, DocumentFile.self]
    }
}

nonisolated enum MotloMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [MotloSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}

enum MotloStore {
    static let appGroup = "group.com.motlo.app"
    static let cloudKitContainer = "iCloud.com.motlo.app"

    static func container() throws -> ModelContainer {
        let schema = Schema(versionedSchema: MotloSchemaV1.self)
        do {
            return try container(schema, cloudKit: .private(cloudKitContainer))
        } catch {
            // Sync could not be set up on this device. The same store file opens
            // without it, so nothing written here is lost or split.
            return try container(schema, cloudKit: .none)
        }
    }

    private static func container(_ schema: Schema,
                                  cloudKit: ModelConfiguration.CloudKitDatabase) throws -> ModelContainer {
        let configuration = ModelConfiguration(schema: schema, groupContainer: .identifier(appGroup),
                                               cloudKitDatabase: cloudKit)
        return try ModelContainer(for: schema, migrationPlan: MotloMigrationPlan.self, configurations: [configuration])
    }
}
