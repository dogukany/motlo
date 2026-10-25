//
//  EmptyGarage.swift
//  motlo
//
//  The Garage with no vehicle in it: what motlo is for and the one button that
//  starts it. On a new device, while cars may still be coming down from
//  iCloud, the bar says so (`SyncPill`); this screen stays as it is and fills
//  as they arrive.
//

import SwiftUI

struct EmptyGarage: View {
    let add: () -> Void

    var body: some View {
        EmptyState(title: "Your garage is empty", systemImage: "car",
                   detail: "Add your car to keep track of what it costs.") {
            Button("Add Vehicle", action: add).emptyStateAction()
        }
    }
}
