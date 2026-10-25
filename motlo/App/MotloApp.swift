//
//  MotloApp.swift
//  motlo
//
//  Entry point: opens the store, shows the tabs and keeps the reminders in
//  step with it. If iCloud sync could not be set up, the app runs on the same
//  store without it and says so in Settings (a debug build also shows why). If
//  the store cannot be opened at all, a screen says so and offers to try again.
//  On a new device the first import from iCloud is waited for (`CloudImport`).
//

import SwiftData
import SwiftUI
import UserNotifications

@main
struct MotloApp: App {
    @State private var store: Result<MotloStore.Opened, any Error>
    @State private var cloudImport: CloudImport
    @State private var router: AppRouter
    @AppStorage(Money.currencyKey) private var currency = Money.localCurrency
    /// Held here: the notification centre keeps only a weak reference.
    private let notificationDelegate: NotificationDelegate

    init() {
        let store = Result { try MotloStore.open() }
        _store = State(initialValue: store)
        _cloudImport = State(initialValue: CloudImport(sync: (try? store.get())?.sync ?? .unavailable(reason: "")))
        let router = AppRouter()
        _router = State(initialValue: router)
        notificationDelegate = NotificationDelegate(router: router)
        UNUserNotificationCenter.current().delegate = notificationDelegate
    }

    var body: some Scene {
        WindowGroup {
            switch store {
            case let .success(opened):
                RootView(router: router)
                    .modifier(ReminderScheduler())
                    .environment(\.storeSync, opened.sync)
                    .environment(cloudImport)
                    .environment(\.currency, currency)
                    .modifier(SyncProblemAlert(sync: opened.sync))
                    .modelContainer(opened.container)
            case let .failure(error):
                StoreUnavailableView(error: error) {
                    store = Result { try MotloStore.open() }
                }
            }
        }
    }
}

extension EnvironmentValues {
    /// Whether the store syncs through iCloud.
    @Entry var storeSync = MotloStore.Sync.iCloud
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
