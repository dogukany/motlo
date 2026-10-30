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
    /// The switch as it now stands; the store follows it at the next launch.
    @State private var iCloudSync = MotloStore.syncIsOn
    @State private var deleting: Vehicle?
    @State private var notificationsAllowed: Bool?
    /// With no iCloud account signed in nothing syncs, so it is said.
    @State private var iCloudAccount: CKAccountStatus?
    /// What a restore from here came to, when it found nothing or failed.
    @State private var restoreOutcome: ProStore.Outcome?

    private static let site = URL(string: "https://motlo.app")!

    var body: some View {
        NavigationStack {
            Form {
                proSection
                Section {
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
                    Button { router.sheet = .vehicle(nil) } label: {
                        Label { Text("Add Vehicle") } icon: { SettingIcon(systemName: "plus", isAction: true) }
                            .foregroundStyle(Color.brand)
                    }
                } header: {
                    SectionTitle("Vehicles")
                }
                Section {
                    NavigationLink(value: Route.currency) {
                        settingRow("Currency", systemImage: "banknote") { Text(verbatim: Money.name(currency)) }
                    }
                    Button { open(UIApplication.openSettingsURLString) } label: {
                        settingRow("Language", systemImage: "globe") { Text(verbatim: languageName) }
                    }
                    Button { open(UIApplication.openNotificationSettingsURLString) } label: {
                        settingRow("Notifications", systemImage: "bell") { notificationsValue }
                    }
                } header: {
                    SectionTitle("Preferences")
                } footer: {
                    Text("""
                    Every amount is in this currency; changing it changes only the symbol. \
                    Language and notifications are chosen for motlo in the iPhone's Settings.
                    """)
                }
                Section {
                    Toggle(isOn: Binding { iCloudSync } set: { isOn in
                        iCloudSync = isOn
                        MotloStore.setSync(isOn)
                    }) {
                        Label { Text("iCloud Sync") } icon: { SettingIcon(systemName: "icloud") }
                    }
                    .tint(Color.brand)
                    // On a new phone the owner's earlier choice may arrive from iCloud a moment after launch.
                    .onReceive(NotificationCenter.default.publisher(
                        for: NSUbiquitousKeyValueStore.didChangeExternallyNotification)) { _ in
                        iCloudSync = MotloStore.syncIsOn
                    }
                } header: {
                    SectionTitle("Data")
                } footer: {
                    iCloudFooter
                }
                Section {
                    Link(destination: Self.site.appending(path: "support")) {
                        Label { Text("Support") } icon: { SettingIcon(systemName: "questionmark.bubble") }
                    }
                    Link(destination: Self.site.appending(path: "privacy")) {
                        Label { Text("Privacy Policy") } icon: { SettingIcon(systemName: "hand.raised") }
                    }
                    Link(destination: Self.site.appending(path: "terms")) {
                        Label { Text("Terms of Use") } icon: { SettingIcon(systemName: "doc.text") }
                    }
                } header: {
                    SectionTitle("About")
                } footer: {
                    // The name and version under everything, as a colophon rather than a row.
                    Text(verbatim: "motlo \(version)")
                        .frame(maxWidth: .infinity)
                        .padding(.top, 16)
                }
                // Links take the tint; the rows read as settings, not as blue text.
                .tint(Color.ink)
            }
            .scrollContentBackground(.hidden)
            .background(Color.canvas)
            .navigationTitle("Settings")
            .confirmsDelete($deleting)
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

    /// What the switch means right now; it takes effect at the next launch (`MotloStore`).
    private var iCloudFooter: Text {
        switch (iCloudSync, sync) {
        case (false, .iCloud):
            return Text("Sync stops once motlo is closed and opened again. Until then, changes still sync.")
        case (true, .off):
            return Text("Sync starts once motlo is closed and opened again.")
        case (false, _):
            return Text("Kept on this iPhone only. What's already in iCloud stays there until you delete it in the iPhone's Settings.")
        case (true, .unavailable):
            return Text("iCloud sync couldn't be set up on this iPhone. Your records are kept on this iPhone only.")
        case (true, .iCloud):
            break
        }
        if let iCloudAccount, iCloudAccount != .available {
            return Text("Sign in to iCloud in the iPhone's Settings to sync. Until then, your records are kept on this iPhone.")
        }
        return Text("Your vehicles, records and files sync through your private iCloud account. motlo's developer can't see them.")
    }

    /// Not Pro: one blue card that says what it opens, the way in, and the
    /// way back for an owner who already bought it. Pro: the plan, quietly.
    @ViewBuilder
    private var proSection: some View {
        if pro.isPro {
            Section {
                settingRow(Text(verbatim: "motlo Pro"), systemImage: "checkmark.seal.fill") {
                    if let plan = pro.activePlan { Text(plan.title) } else { Text("On") }
                }
                if pro.activePlan != .lifetime {
                    Link(destination: URL(string: "https://apps.apple.com/account/subscriptions")!) {
                        Label { Text("Manage Subscription") } icon: { SettingIcon(systemName: "creditcard") }
                    }
                    .foregroundStyle(Color.ink)
                }
            }
        } else {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.seal.fill")
                        Text(verbatim: "motlo Pro")
                    }
                    .font(.headline)
                    Text("Every car in the household, every reminder, reports and export.")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                    // Plain buttons, so each one in the row answers only its own tap.
                    HStack(spacing: 16) {
                        Button { router.sheet = .pro } label: {
                            Text("Get motlo Pro")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.brand)
                                .padding(.horizontal, 16)
                                .frame(height: 34)
                                .background(.white, in: .capsule)
                        }
                        Button(action: restore) {
                            ViewThatFits(in: .horizontal) {
                                Text("Restore Purchases")
                                Text("Restore")
                            }
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.85))
                        }
                        .disabled(pro.isWorking)
                    }
                    .buttonStyle(.plain)
                    .lineLimit(1)
                    .padding(.top, 10)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .background(Color.brand, in: .rect(cornerRadius: 20, style: .continuous))
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
        }
    }

    /// A setting as iOS lists one: its symbol in a tile, its name, what it is set to.
    private func settingRow(_ title: LocalizedStringKey, systemImage: String,
                            @ViewBuilder value: () -> some View) -> some View {
        settingRow(Text(title), systemImage: systemImage, value: value)
    }

    private func settingRow(_ title: Text, systemImage: String, @ViewBuilder value: () -> some View) -> some View {
        LabeledContent {
            value().foregroundStyle(Color.inkMuted)
        } label: {
            Label { title } icon: { SettingIcon(systemName: systemImage) }
                .foregroundStyle(Color.ink)
        }
    }

    /// The car by its plate, the way motlo knows it everywhere.
    private func vehicleRow(_ vehicle: Vehicle) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: vehicle.displayName)
                    .font(.body.weight(.semibold))
                if let subtitle = vehicle.subtitle.nonEmpty {
                    Text(verbatim: subtitle)
                        .font(.footnote)
                        .foregroundStyle(Color.inkMuted)
                }
            }
            .lineLimit(1)
            Spacer(minLength: 8)
            if let plate = vehicle.plate {
                PlateView(text: plate, height: 26)
            }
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

/// A section's name small and quiet, as walti's: iOS 26's own headers
/// read as large as the rows under them.
private struct SectionTitle: View {
    let title: LocalizedStringKey

    init(_ title: LocalizedStringKey) { self.title = title }

    var body: some View {
        Text(title)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color.inkMuted)
            .textCase(nil)
    }
}

/// iOS Settings' tiles, in motlo's grey: the symbol tells the row, colour stays with actions.
private struct SettingIcon: View {
    let systemName: String
    var isAction = false

    @ScaledMetric(relativeTo: .body) private var size = 30.0

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.48, weight: .medium))
            .foregroundStyle(isAction ? Color.white : Color.ink)
            .frame(width: size, height: size)
            .background(isAction ? Color.brand : Color.tile, in: .rect(cornerRadius: size * 0.26, style: .continuous))
            .accessibilityHidden(true)
    }
}
