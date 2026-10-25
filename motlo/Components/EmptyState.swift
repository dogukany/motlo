//
//  EmptyState.swift
//  motlo
//
//  A whole screen with nothing on it yet, the same everywhere: iOS's own empty
//  view on the canvas, a system symbol from the tabs' family, what goes here
//  in a title and a line, and, when something can be added, the one action
//  that adds it as a blue capsule. No mascot or app icon: the screen is about
//  the owner's car, not about motlo. Empty cards on the Garage use
//  `EmptyRow` instead.
//

import SwiftUI

struct EmptyState<Actions: View>: View {
    let title: LocalizedStringKey
    let systemImage: String
    let detail: LocalizedStringKey
    @ViewBuilder var actions: Actions

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: systemImage)
        } description: {
            Text(detail)
        } actions: {
            actions
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Centred on the screen, not under whatever bar the tab has: every
        // empty screen then sits at the same height.
        .ignoresSafeArea(.container, edges: .top)
        .background(Color.canvas)
    }
}

extension EmptyState where Actions == EmptyView {
    init(title: LocalizedStringKey, systemImage: String, detail: LocalizedStringKey) {
        self.init(title: title, systemImage: systemImage, detail: detail) { EmptyView() }
    }
}

extension View {
    /// The one action of an empty screen.
    func emptyStateAction() -> some View {
        buttonStyle(.borderedProminent).buttonBorderShape(.capsule).controlSize(.large)
    }
}
