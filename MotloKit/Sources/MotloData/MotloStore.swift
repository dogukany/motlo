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

    /// `inMemory` is for tests and previews.
    public static func container(inMemory: Bool = false) throws -> ModelContainer {
        let schema = schema
        let configuration = inMemory
            ? ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            : ModelConfiguration(schema: schema, groupContainer: .identifier(appGroup), cloudKitDatabase: .none)
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}
