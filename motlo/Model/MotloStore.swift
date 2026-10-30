import Foundation
import SwiftData

/// One store in the app's own container, synced through the owner's private
/// iCloud database once sync is turned on in Settings.
///
/// The switch is read once, when the store opens at launch, as Apple's
/// engineers advise (cloudKitDatabase `.none` at load, history kept so sync
/// catches up when it is back on). It can't change while the app runs:
/// SwiftData offers no way to, and a container opened again sits beside the
/// old one on the same file while the old one keeps syncing (2026-10-26,
/// measured; Core Data reports it as error 134410). Turned off here, the data
/// stays on this iPhone; turned off in iOS's own iCloud settings, the
/// framework deletes this iPhone's copy until it is back on.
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
        /// Turned off in Settings, or the debug demo data.
        case off
        /// Sync couldn't be set up: the same file, on this iPhone only.
        case unavailable(reason: String)
    }

    struct Opened {
        let container: ModelContainer
        let sync: Sync
    }

    /// Settings' switch, off until it is turned on. Once chosen on this
    /// iPhone it stays this iPhone's; where it never was (a new phone, motlo
    /// installed again) it follows the owner's last choice on any of theirs,
    /// kept in iCloud's key-value store, which syncs apart from the records.
    static var syncIsOn: Bool {
        if let chosen = UserDefaults.standard.object(forKey: PreferenceKey.iCloudSync) as? Bool { return chosen }
        return NSUbiquitousKeyValueStore.default.bool(forKey: PreferenceKey.iCloudSync)
    }

    static func setSync(_ isOn: Bool) {
        UserDefaults.standard.set(isOn, forKey: PreferenceKey.iCloudSync)
        NSUbiquitousKeyValueStore.default.set(isOn, forKey: PreferenceKey.iCloudSync)
    }

    /// If sync can't be set up, the same file opens without it, so nothing is
    /// split. Off is said explicitly: the CloudKit entitlement turns it on by default.
    static func open() throws -> Opened {
        let schema = Schema(versionedSchema: MotloSchemaV1.self)
        #if DEBUG
        if DemoData.isOn { return Opened(container: try DemoData.container(schema), sync: .off) }
        #endif
        guard syncIsOn else {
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
        [Vehicle.self, VehicleRecord.self, Document.self, Reminder.self, Attachment.self, Contact.self]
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
