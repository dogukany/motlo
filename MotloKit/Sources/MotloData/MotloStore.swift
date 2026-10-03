//
//  MotloStore.swift
//  MotloData
//
//  The app's single store, kept in the App Group:
//
//    Vehicle   the car
//    Expense   something paid for it
//
//  One file, two ways of opening it. With Pro it mirrors to the owner's
//  private iCloud database; without, it stays on this device. SwiftData keeps
//  persistent history either way, so data entered before Pro uploads once sync
//  is turned on.
//
//  The schema is not versioned: motlo has never shipped, so the models change
//  freely. From the first App Store release on, this becomes a `VersionedSchema`
//  and further changes come with a `SchemaMigrationPlan`.
//
//  Models follow CloudKit's rules: every attribute has a default or is
//  optional, every relationship is optional and has an inverse, and there are
//  no unique constraints. Enums are stored as raw strings with typed accessors.
//

import Foundation
import SwiftData

public enum MotloStore {
    public static let appGroup = "group.com.motlo.app"
    public static let cloudKitContainer = "iCloud.com.motlo.app"

    public static var schema: Schema {
        Schema([Vehicle.self, Expense.self])
    }

    /// `cloud` mirrors to iCloud; `inMemory` is for tests and previews and never syncs.
    public static func container(cloud: Bool, inMemory: Bool = false) throws -> ModelContainer {
        let schema = schema
        let configuration = inMemory
            ? ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
            : ModelConfiguration(schema: schema, groupContainer: .identifier(appGroup),
                                 cloudKitDatabase: cloud ? .private(cloudKitContainer) : .none)
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}
