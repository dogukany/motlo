//
//  MotloStore.swift
//  MotloData
//
//  The app's single store, kept in the App Group, and the five models in it:
//
//    Vehicle           the car, and what can be read off it
//    VehicleRecord     something that happened and was paid for
//    VehicleReminder   something still to come, by date or by mileage
//    OdometerReading   one mileage entry — the only place a mileage is stored
//    VehicleDocument   a PDF or photo, kept with the vehicle or with a record
//
//  The schema is not versioned: motlo has never shipped, so the models change
//  freely. From the first App Store release on, this becomes a `VersionedSchema`
//  and further changes come with a `SchemaMigrationPlan`.
//
//  Written to CloudKit's rules so sync can be turned on later without a
//  migration: every attribute has a default or is optional, every relationship
//  is optional and has an inverse, and there are no unique constraints. Enums
//  are stored as raw strings with typed accessors beside each model.
//
//  iCloud sync is off; turning it on only changes `cloudKitDatabase`.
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
