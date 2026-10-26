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
