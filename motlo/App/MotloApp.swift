import SwiftData
import SwiftUI
import UserNotifications

@main
struct MotloApp: App {
    /// Opened once a launch, syncing or not: SwiftData never lets go of a
    /// store while the app runs (2026-10-26, measured: a container opened
    /// again sat beside the old one on the same file, and the old one kept
    /// syncing), so Pro or the iCloud switch changes sync at the next launch.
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
        let store = Result { try MotloStore.open(cloud: Self.syncs(isPro: pro.isPro)) }
        _store = State(initialValue: store)
        _cloudImport = State(initialValue: CloudImport(sync: (try? store.get())?.sync ?? .off))
        let router = AppRouter()
        _router = State(initialValue: router)
        notificationDelegate = Notifications.Delegate(router: router)
        UNUserNotificationCenter.current().delegate = notificationDelegate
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
                        store = Result { try MotloStore.open(cloud: Self.syncs(isPro: pro.isPro)) }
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

    /// Pro syncs, unless it is turned off on this iPhone in Settings.
    static func syncs(isPro: Bool) -> Bool {
        isPro && UserDefaults.standard.object(forKey: PreferenceKey.iCloudSync) as? Bool ?? true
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
            Link("Contact Support", destination: URL(string: "https://motlo.app/support")!)
        }
    }
}
