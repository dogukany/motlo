//
//  MotloApp.swift
//  motlo
//
//  Entry point: opens the store on this device and shows the garage.
//

import SwiftData
import SwiftUI

@main
struct MotloApp: App {
    private let container: ModelContainer

    init() {
        do {
            container = try MotloStore.container()
        } catch {
            // Without the store there is nothing meaningful to show.
            fatalError("motlo: data store could not be opened: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            GarageView()
        }
        .modelContainer(container)
    }
}
