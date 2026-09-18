//
//  MotloStore.swift
//  MotloData
//
//  The app's single data store, in the App Group so the widget reads the same
//  data. iCloud sync is off; turning it on only changes `cloudKitDatabase`, the
//  models already follow CloudKit's rules.
//

import SwiftData

public enum MotloStore {
    /// Shared by the app and its widget.
    public static let appGroup = "group.com.app.motlo"

    public static func container(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema(versionedSchema: MotloSchemaV1.self)
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory,
                                               groupContainer: inMemory ? .none : .identifier(appGroup),
                                               cloudKitDatabase: .none)
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}
