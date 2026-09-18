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
    public static let appGroup = "group.com.app.motlo"
    private static let storeFilename = "default.store"
    private static let migratedKey = "com.app.motlo.migratedAppGroupStore"

    public static func container(inMemory: Bool = false) throws -> ModelContainer {
        if !inMemory { migrateFromAppSandboxIfNeeded() }
        let schema = Schema(versionedSchema: MotloSchemaV1.self)
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory,
                                               groupContainer: inMemory ? .none : .identifier(appGroup),
                                               cloudKitDatabase: .none)
        return try ModelContainer(for: schema, configurations: [configuration])
    }

    /// Vehicles added before the store moved into the App Group (TestFlight build 3 and
    /// earlier) live in the app's own container. Carried over once, so updating to this
    /// build doesn't quietly start everyone with an empty garage.
    private static func migrateFromAppSandboxIfNeeded() {
        let defaults = UserDefaults(suiteName: appGroup) ?? .standard
        guard !defaults.bool(forKey: migratedKey) else { return }
        defaults.set(true, forKey: migratedKey)

        guard let groupSupport = FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
            .appendingPathComponent("Library/Application Support"),
            let sandboxSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        else { return }
        copyStore(named: storeFilename, from: sandboxSupport, to: groupSupport, fileManager: .default)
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
