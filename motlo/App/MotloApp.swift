import MotloKit
import SwiftData
import SwiftUI
import UserNotifications

@main
struct MotloApp: App {
    /// Opened once a launch, syncing unless turned off (`MotloStore`).
    @State private var store: Result<MotloStore.Opened, any Error>
    @State private var pro: ProStore
    @State private var cloudImport: CloudImport
    @State private var router: AppRouter
    @AppStorage(PreferenceKey.onboardingDone) private var onboardingDone = false
    @AppStorage(PreferenceKey.currency) private var currency = Money.localCurrency
    /// Held here: the notification centre keeps only a weak reference.
    private let notificationDelegate: Notifications.Delegate

    init() {
        let pro = ProStore()
        _pro = State(initialValue: pro)
        // Asks iCloud for the owner's sync choice, which a new phone doesn't have yet;
        // what is already on this one is read at once (`MotloStore.syncIsOn`).
        NSUbiquitousKeyValueStore.default.synchronize()
        let store = Result { try Self.openStore() }
        _store = State(initialValue: store)
        _cloudImport = State(initialValue: CloudImport(sync: try? store.get().sync))
        let router = AppRouter()
        _router = State(initialValue: router)
        notificationDelegate = Notifications.Delegate(router: router)
        UNUserNotificationCenter.current().delegate = notificationDelegate
    }

    /// The debug demo data opens in memory instead, leaving the real store alone.
    private static func openStore() throws -> MotloStore.Opened {
        #if DEBUG
        if DemoData.isOn { return MotloStore.Opened(container: try DemoData.container(MotloStore.schema), sync: .off) }
        #endif
        return try MotloStore.open()
    }

    var body: some Scene {
        WindowGroup {
            Group {
                switch store {
                case let .success(opened):
                    RootView(router: router)
                        .modifier(Notifications.Scheduler())
                        .environment(\.storeSync, opened.sync)
                        .environment(cloudImport)
                        .environment(\.currency, currency)
                        .modifier(SyncProblemAlert(sync: opened.sync))
                        .modelContainer(opened.container)
                case let .failure(error):
                    StoreUnavailableView(error: error) {
                        store = Result { try Self.openStore() }
                        cloudImport = CloudImport(sync: try? store.get().sync)
                    }
                }
            }
            .fullScreenCover(isPresented: Binding { !onboardingDone } set: { onboardingDone = !$0 }) {
                OnboardingView()
            }
            .environment(pro)
            .task { await pro.start() }
        }
    }
}

extension EnvironmentValues {
    @Entry var storeSync = MotloStore.Sync.off
    @Entry var currency = Money.localCurrency
}

/// A debug build says at once why sync could not be set up; a release build
/// shows it as unavailable in Settings.
private struct SyncProblemAlert: ViewModifier {
    let sync: MotloStore.Sync
    @State private var shown = true

    func body(content: Content) -> some View {
        #if DEBUG
        if case let .unavailable(reason) = sync {
            content.alert(Text(verbatim: "iCloud sync is off"), isPresented: $shown) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(verbatim: reason)
            }
        } else {
            content
        }
        #else
        content
        #endif
    }
}

private struct StoreUnavailableView: View {
    let error: any Error
    let retry: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("motlo can't open its data", systemImage: "exclamationmark.icloud")
        } description: {
            VStack(spacing: 8) {
                Text("Your records weren't changed. Try again, or contact support if this keeps happening.")
                #if DEBUG
                Text(verbatim: String(describing: error))
                    .font(.footnote.monospaced())
                    .textSelection(.enabled)
                #endif
            }
        } actions: {
            Button("Try Again", action: retry)
                .buttonStyle(.borderedProminent)
            Link("Contact Support", destination: .website.appending(path: "support"))
        }
    }
}
