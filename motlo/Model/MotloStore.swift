import Foundation
import SwiftData

/// One store in the app's own container, synced through the owner's private
/// iCloud database for everyone. Sync is turned off with iOS's own iCloud
/// switch for motlo, not one of ours: SwiftData can't let go of a store while
/// the app runs, so an in-app switch meant a relaunch, two containers on one
/// file and a store opened both ways, which Apple advises against
/// (2026-10-26). Without an iCloud account the store simply stays on the
/// device until one signs in.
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
        /// Not syncing on purpose: the debug demo data, kept in memory.
        case off
        /// Sync couldn't be set up: the same file, on this device only.
        case unavailable(reason: String)
    }

    struct Opened {
        let container: ModelContainer
        let sync: Sync
    }

    /// If sync can't be set up, the same file opens without it, so nothing is split.
    static func open() throws -> Opened {
        let schema = Schema(versionedSchema: MotloSchemaV1.self)
        #if DEBUG
        if DemoData.isOn { return Opened(container: try DemoData.container(schema), sync: .off) }
        #endif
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
