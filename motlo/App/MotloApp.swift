//
//  MotloApp.swift
//  motlo
//
//  Entry point: opens the store, shows the tabs and keeps the reminders in
//  step with it. If iCloud sync could not be set up, the app runs on the same
//  store without it and says so in Settings (a debug build also shows why). If
//  the store cannot be opened at all, a screen says so and offers to try again.
//  On a new device the first import from iCloud is waited for (`CloudImport`).
//  The store syncs only with Pro (`ProStore`): when Pro starts or ends it is
//  let go and opened again the other way, the screens gone in between so the
//  file is never open twice. The onboarding, on the first launch, sits over
//  all of it.
//

import SwiftData
import SwiftUI
import UserNotifications

@main
struct MotloApp: App {
    /// Nil only for the moment the store is reopened.
    @State private var store: Result<MotloStore.Opened, any Error>?
    @State private var pro: ProStore
    @State private var cloudImport: CloudImport
    @State private var router: AppRouter
    /// The onboarding is shown once, on the first launch, over everything, so
    /// a store reopened underneath (Pro restored on a new phone) never takes
    /// it away half read.
    @AppStorage(PreferenceKey.onboardingDone) private var onboardingDone = false
    @AppStorage(PreferenceKey.currency) private var currency = Money.localCurrency
    /// Held here: the notification centre keeps only a weak reference.
    private let notificationDelegate: Notifications.Delegate

    init() {
        let pro = ProStore()
        _pro = State(initialValue: pro)
        let store = Result { try MotloStore.open(cloud: pro.isPro) }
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
                case let .success(opened)?:
                    RootView(router: router)
                        .modifier(Notifications.Scheduler())
                        .environment(\.storeSync, opened.sync)
                        .environment(cloudImport)
                        .environment(\.currency, currency)
                        .modifier(SyncProblemAlert(sync: opened.sync))
                        .modelContainer(opened.container)
                case let .failure(error)?:
                    StoreUnavailableView(error: error) {
                        store = Result { try MotloStore.open(cloud: pro.isPro) }
                    }
                case nil:
                    Color.canvas.ignoresSafeArea()
                }
            }
            .fullScreenCover(isPresented: Binding { !onboardingDone } set: { onboardingDone = !$0 }) {
                OnboardingView()
            }
            .environment(pro)
            .task { await pro.start() }
            .onChange(of: pro.isPro) { _, isPro in
                Task { await reopenStore(cloud: isPro) }
            }
        }
    }
}

extension MotloApp {
    /// Lets the store go and opens it again, synced or not. A frame for the
    /// screens holding the old container to go away first.
    @MainActor
    private func reopenStore(cloud: Bool) async {
        if case let .success(opened)? = store, (opened.sync == .off) == !cloud { return }
        store = nil
        try? await Task.sleep(for: .milliseconds(150))
        let reopened = Result { try MotloStore.open(cloud: cloud) }
        // Pro restored on a new phone: its data is only now coming down.
        cloudImport = CloudImport(sync: (try? reopened.get())?.sync ?? .off)
        store = reopened
    }
}

extension EnvironmentValues {
    /// Whether the store syncs through iCloud.
    @Entry var storeSync = MotloStore.Sync.off
    /// The currency every amount is in, chosen in Settings.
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

/// The store could not be opened: nothing to show but the way to try again,
/// or to ask for help.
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
