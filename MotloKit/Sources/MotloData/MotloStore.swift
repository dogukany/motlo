//
//  MotloStore.swift
//  MotloData
//
//  The app's single data store, in the App Group so the widget reads the same
//  data. iCloud sync is off; turning it on only changes `cloudKitDatabase`, the
//  models already follow CloudKit's rules.
//

import Foundation
import SwiftData

public enum MotloStore {
    /// Shared by the app and its widget.
    public static let appGroup = "group.com.motlo.app"
    /// The bundle ID and App Group before the rename away from `com.app.motlo`. Only used
    /// to recover a device's data once; the entitlement for it is temporary.
    private static let legacyAppGroup = "group.com.app.motlo"
    private static let storeFilename = "default.store"
    private static let migratedKey = "com.motlo.app.migratedAppGroupStore"

    public static func container(inMemory: Bool = false) throws -> ModelContainer {
        if !inMemory { migrateIfNeeded() }
        let schema = Schema(versionedSchema: MotloSchemaV1.self)
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory,
                                               groupContainer: inMemory ? .none : .identifier(appGroup),
                                               cloudKitDatabase: .none)
        return try ModelContainer(for: schema, configurations: [configuration])
    }

    /// Vehicles added before this App Group existed live either in the previous
    /// `group.com.app.motlo` (TestFlight build 3 and later, before the bundle ID rename) or,
    /// before that, in the app's own sandbox container. Carried over once, so updating to
    /// this build doesn't quietly start everyone with an empty garage.
    private static func migrateIfNeeded() {
        let defaults = UserDefaults(suiteName: appGroup) ?? .standard
        guard !defaults.bool(forKey: migratedKey) else { return }
        defaults.set(true, forKey: migratedKey)

        guard let groupSupport = FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
            .appendingPathComponent("Library/Application Support")
        else { return }

        let legacyGroupSupport = FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: legacyAppGroup)?
            .appendingPathComponent("Library/Application Support")
        let sandboxSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        let source = [legacyGroupSupport, sandboxSupport].compactMap { $0 }
            .first { FileManager.default.fileExists(atPath: $0.appendingPathComponent(storeFilename).path) }
        guard let source else { return }
        copyStore(named: storeFilename, from: source, to: groupSupport, fileManager: .default)
    }

    /// Copies a SwiftData store and its `-wal`/`-shm` sidecars from `source` to
    /// `destination`, overwriting anything already there; does nothing without a source.
    public static func copyStore(named name: String, from source: URL, to destination: URL, fileManager: FileManager) {
        guard fileManager.fileExists(atPath: source.appendingPathComponent(name).path) else { return }
        try? fileManager.createDirectory(at: destination, withIntermediateDirectories: true)
        for suffix in ["", "-wal", "-shm"] {
            let file = name + suffix
            try? fileManager.removeItem(at: destination.appendingPathComponent(file))
            try? fileManager.copyItem(at: source.appendingPathComponent(file), to: destination.appendingPathComponent(file))
        }
    }
}
