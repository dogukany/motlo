import CloudKit
import SwiftData
import SwiftUI
import UserNotifications

struct SettingsView: View {
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.storeSync) private var sync
    @Environment(\.currency) private var currency
    @Environment(AppRouter.self) private var router
    @Environment(ProStore.self) private var pro
    @AppStorage(PreferenceKey.iCloudSync) private var iCloudSync = true
    @State private var deleting: Vehicle?
    @State private var notificationsAllowed: Bool?
    /// Sync on with no iCloud account signed in syncs nothing, so it is said.
    @State private var iCloudAccount: CKAccountStatus?
    /// What a restore from here came to, when it found nothing or failed.
    @State private var restoreOutcome: ProStore.Outcome?

    private static let site = URL(string: "https://motlo.app")!

    var body: some View {
        NavigationStack {
            Form {
                proSection
                Section("Vehicles") {
                    ForEach(vehicles) { vehicle in
                        Button { router.sheet = .vehicle(vehicle) } label: { vehicleRow(vehicle) }
                            // Here as well as in its form: a car kept read-only
                            // after Pro opens motlo Pro instead, and is still deleted.
                            .swipeActions {
                                Button("Delete", systemImage: "trash", role: .destructive) { deleting = vehicle }
                            }
                            .contextMenu {
                                Button("Delete", systemImage: "trash", role: .destructive) { deleting = vehicle }
                            }
                    }
                    Button("Add Vehicle", systemImage: "plus") { router.sheet = .vehicle(nil) }
                }
                Section {
                    NavigationLink(value: Route.currency) {
                        LabeledContent("Currency", value: Money.name(currency))
                    }
                } footer: {
                    Text("Every amount is in this currency. Changing it changes only the symbol shown.")
                }
                Section {
                    Button { open(UIApplication.openSettingsURLString) } label: {
                        LabeledContent("Language", value: languageName)
                    }
                    Button { open(UIApplication.openNotificationSettingsURLString) } label: {
                        LabeledContent("Notifications") { notificationsValue }
                    }
                } footer: {
                    Text("motlo uses the language and the notifications you choose for it in the iPhone's Settings.")
                }
                .tint(Color.ink)
                Section {
                    Toggle("iCloud Sync", isOn: Binding { pro.isPro && iCloudSync } set: { isOn in
                        iCloudSync = isOn
                        // Without Pro it offers Pro, and sync starts with it.
                        if !pro.isPro { router.sheet = .pro }
                    })
                } footer: {
                    iCloudFooter
                }
                Section("About") {
                    Link("Privacy Policy", destination: Self.site.appending(path: "privacy"))
                    Link("Terms of Use", destination: Self.site.appending(path: "terms"))
                    Link("Support", destination: Self.site.appending(path: "support"))
                    LabeledContent("Version", value: version)
                }
                .tint(Color.ink)
            }
            .navigationTitle("Settings")
            .confirmsDelete($deleting, title: Text("Delete this vehicle?"),
                            message: Text("Everything written down for it is deleted too, on every device that syncs with it."),
                            button: Text("Delete Vehicle"))
            .alert(Text(verbatim: "motlo Pro"), isPresented: Binding { restoreOutcome != nil } set: { _ in
                restoreOutcome = nil
            }) {
                Button("OK", role: .cancel) {}
            } message: {
                if let restoreOutcome { Text(restoreOutcome.message) }
            }
            .pushDestinations()
            .task(id: scenePhase) {
                await readNotificationSettings()
                iCloudAccount = try? await CKContainer(identifier: MotloStore.cloudKitContainer).accountStatus()
            }
        }
    }

    /// What the switch means right now on this iPhone.
    private var iCloudFooter: Text {
        // The store opens syncing or not once a launch (MotloApp.store).
        let wanted = pro.isPro && iCloudSync
        if sync == .iCloud, !wanted {
            return Text("Sync stops the next time you open motlo. Until then, changes still sync.")
        }
        if sync == .off, wanted {
            return Text("Sync starts the next time you open motlo.")
        }
        if !pro.isPro {
            return Text("Your records are kept on this iPhone and in its iCloud Backup. With Pro they sync to all your iPhones.")
        }
        if !iCloudSync {
            return Text("Off on this iPhone. Your other iPhones keep syncing; turn it back on and changes from here sync too.")
        }
        if case .unavailable = sync {
            return Text("iCloud sync couldn't be set up on this iPhone. Your records are kept on this iPhone only.")
        }
        if let iCloudAccount, iCloudAccount != .available {
            return Text("Sign in to iCloud in the iPhone's Settings to sync. Until then, your records are kept on this iPhone.")
        }
        return Text("Your vehicles, records and files sync through your private iCloud account. motlo's developer can't see them.")
    }

    private var proSection: some View {
        Section {
            if pro.isPro {
                LabeledContent {
                    if let plan = pro.activePlan { Text(plan.title) } else { Text("On") }
                } label: {
                    Label { Text(verbatim: "motlo Pro") } icon: { Image(systemName: "checkmark.seal.fill") }
                }
                if pro.activePlan != .lifetime {
                    Link("Manage Subscription", destination: URL(string: "https://apps.apple.com/account/subscriptions")!)
                }
            } else {
                Button { router.sheet = .pro } label: {
                    Label { Text("Get motlo Pro") } icon: { Image(systemName: "checkmark.seal") }
                }
                Button("Restore Purchases", action: restore)
                    .disabled(pro.isWorking)
            }
        } footer: {
            if !pro.isPro {
                Text("Every car in the household, and iCloud sync to all your iPhones.")
            }
        }
    }

    private func vehicleRow(_ vehicle: Vehicle) -> some View {
        HStack(spacing: 12) {
            RowIcon(systemName: "car")
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: vehicle.displayName)
                    .font(.subheadline.weight(.semibold))
                if let plate = vehicle.plate {
                    Text(verbatim: plate)
                        .font(.footnote)
                        .foregroundStyle(Color.inkMuted)
                }
            }
            .lineLimit(1)
        }
        .foregroundStyle(Color.ink)
    }

    @ViewBuilder
    private var notificationsValue: some View {
        switch notificationsAllowed {
        case true?: Text("On")
        case false?: Text("Off")
        case nil: EmptyView()
        }
    }

    private var languageName: String {
        let code = Bundle.main.preferredLocalizations.first ?? "en"
        return Locale.current.localizedString(forLanguageCode: code)?.localizedCapitalized ?? code
    }

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? ""
        let build = info?["CFBundleVersion"] as? String ?? ""
        return "\(short) (\(build))"
    }

    /// Pro turning on says it worked; anything else is said here.
    private func restore() {
        Task {
            await pro.restore()
            restoreOutcome = pro.outcome
            pro.outcome = nil
        }
    }

    private func open(_ string: String) {
        if let url = URL(string: string) { openURL(url) }
    }

    /// Read again on coming back, in case they were changed in Settings.
    private func readNotificationSettings() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        notificationsAllowed = switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral: true
        case .denied: false
        default: nil
        }
    }
}
