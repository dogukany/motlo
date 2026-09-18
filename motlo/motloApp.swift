//
//  MotloApp.swift
//  motlo
//
//  Giriş noktası: veri deposunu kurar ve kök görünümü açar. İş kuralları ve
//  modeller MotloKit paketinde.
//

import MotloData
import SwiftData
import SwiftUI

@main
struct MotloApp: App {
    private let container: ModelContainer

    init() {
        do {
            container = try MotloStore.container()
        } catch {
            // Depo açılamıyorsa uygulama anlamlı bir şey gösteremez.
            fatalError("motlo: data store could not be opened: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(container)
    }
}
