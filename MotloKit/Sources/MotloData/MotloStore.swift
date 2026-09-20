//
//  MotloStore.swift
//  MotloData
//
//  The app's single store, kept in the App Group. iCloud sync is off; turning it
//  on only changes `cloudKitDatabase`, since the models already follow
//  CloudKit's rules.
//

import Foundation
import SwiftData

public enum MotloStore {
    public static let appGroup = "group.com.motlo.app"

    public static var schema: Schema {
        Schema([Vehicle.self, VehicleRecord.self, VehicleReminder.self, OdometerReading.self, VehicleDocument.self])
    }

    /// `inMemory` is for tests and previews; `url` puts the store somewhere else,
    /// which the Mac tests need because there is no App Group there.
    public static func container(inMemory: Bool = false, url: URL? = nil) throws -> ModelContainer {
        let schema = schema
        let configuration: ModelConfiguration
        if inMemory {
            configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        } else if let url {
            configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        } else {
            configuration = ModelConfiguration(schema: schema, groupContainer: .identifier(appGroup),
                                               cloudKitDatabase: .none)
        }
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}
