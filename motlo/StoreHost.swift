//
//  StoreHost.swift
//  motlo
//
//  Opens the store the way Pro says — mirrored to iCloud or kept on this
//  device — and reopens it when Pro starts or ends. The screens are let go
//  before the new container opens, so the file is never open twice.
//

import MotloData
import MotloDomain
import SwiftData
import SwiftUI

/// What Settings says about sync.
enum SyncState: Equatable {
    /// Free plan: only on this device.
    case local
    /// Pro: mirrored to the private iCloud database.
    case cloud
    /// Pro, but the synced store didn't open; working on this device for now.
    case cloudFailed
}

extension EnvironmentValues {
    @Entry var syncState = SyncState.local
}

struct StoreHost<Content: View>: View {
    @Environment(PremiumStore.self) private var premium
    @ViewBuilder let content: () -> Content
    @State private var store: OpenStore?

    var body: some View {
        Group {
            if let store {
                content()
                    .modelContainer(store.container)
                    .environment(\.syncState, store.state)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.canvas)
            }
        }
        .task(id: premium.isPro) {
            await open(cloud: SyncPolicy.isCloudEnabled(isPro: premium.isPro))
        }
    }

    private func open(cloud: Bool) async {
        if store?.requestedCloud == cloud { return }
        if store != nil {
            store = nil
            // A frame for the screens holding the old container to go away.
            try? await Task.sleep(for: .milliseconds(150))
        }
        store = OpenStore.open(cloud: cloud)
    }
}

private struct OpenStore {
    let container: ModelContainer
    let requestedCloud: Bool
    let state: SyncState

    static func open(cloud: Bool) -> OpenStore {
        guard cloud else { return OpenStore(container: local(), requestedCloud: false, state: .local) }
        if let container = try? MotloStore.container(cloud: true) {
            return OpenStore(container: container, requestedCloud: true, state: .cloud)
        }
        return OpenStore(container: local(), requestedCloud: true, state: .cloudFailed)
    }

    private static func local() -> ModelContainer {
        do {
            return try MotloStore.container(cloud: false)
        } catch {
            // Without the store there is nothing meaningful to show.
            fatalError("motlo: data store could not be opened: \(error)")
        }
    }
}
