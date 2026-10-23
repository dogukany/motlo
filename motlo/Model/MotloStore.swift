//
//  MotloStore.swift
//  motlo
//
//  The app's single store, kept in the App Group, on this device only:
//
//    Vehicle      the car
//    Expense      something paid for it
//    Obligation   something it is kept up to date on, with an end date to be reminded of
//
//  The schema is not versioned: motlo has never shipped, so the models change
//  freely. From the first App Store release on, this becomes a `VersionedSchema`
//  and further changes come with a `SchemaMigrationPlan`.
//
//  Models already follow CloudKit's rules, so sync can be added later by
//  changing only `cloudKitDatabase`: every attribute has a default or is
//  optional, every relationship is optional and has an inverse, and there are
//  no unique constraints. Enums are stored as raw strings with typed accessors.
//

import Foundation
import SwiftData

enum MotloStore {
    static let appGroup = "group.com.motlo.app"

    static var schema: Schema {
        Schema([Vehicle.self, Expense.self, Obligation.self])
    }

    static func container() throws -> ModelContainer {
        let configuration = ModelConfiguration(schema: schema, groupContainer: .identifier(appGroup),
                                               cloudKitDatabase: .none)
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}
