//
//  MotloStore.swift
//  MotloData
//
//  The app's single data store. iCloud sync is off; turning it on only changes
//  `cloudKitDatabase`, the models already follow CloudKit's rules.
//

import SwiftData

public enum MotloStore {
    public static func container(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema(versionedSchema: MotloSchemaV1.self)
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory, cloudKitDatabase: .none)
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}
