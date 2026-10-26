import Foundation
import SwiftData

/// One store in the app's own container; with Pro, synced through the owner's
/// private iCloud database.
///
/// CloudKit's rules hold for every model: each attribute has a default or is
/// optional, each relationship is optional with an inverse and a delete rule,
/// nothing is unique, enums are raw strings. Rules the store can't hold
/// (readings in order, one registration) are kept by the forms, which can't
/// write a value that breaks them.
enum MotloStore {
    static let cloudKitContainer = "iCloud.com.motlo.app"

    enum Sync: Equatable {
        case iCloud
        /// The free plan: kept on this device and in its iCloud Backup.
        case off
        /// Pro, but sync couldn't be set up.
        case unavailable(reason: String)
    }

    struct Opened {
        let container: ModelContainer
        let sync: Sync
    }

    /// If sync can't be set up, the same file opens without it, so nothing is
    /// split. Without Pro, sync is turned off explicitly: the CloudKit
    /// entitlement turns it on by default.
    static func open(cloud: Bool) throws -> Opened {
        let schema = Schema(versionedSchema: MotloSchemaV1.self)
        #if DEBUG
        if DemoData.isOn { return Opened(container: try DemoData.container(schema), sync: .off) }
        #endif
        guard cloud else {
            return Opened(container: try container(schema, cloudKit: .none), sync: .off)
        }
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

/// Edited in place until the first App Store release; frozen then, and every
/// later change is a new `VersionedSchema` with a migration stage.
nonisolated enum MotloSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] {
        [Vehicle.self, VehicleRecord.self, Document.self, Reminder.self, Attachment.self]
    }
}

extension ModelContext {
    /// What a form saves is already valid, so this fails only when the store
    /// can't write; then every unsaved change is put back.
    func saveOrRollback() throws {
        do {
            try save()
        } catch {
            rollback()
            throw error
        }
    }

    func deleteAndSave(_ model: some PersistentModel) throws {
        delete(model)
        try saveOrRollback()
    }
}
