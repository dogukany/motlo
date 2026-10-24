//
//  SettingsView.swift
//  motlo
//
//  The few things there are to set: the cars, each edited or added here; the
//  currency every amount is in; the language and the notifications, which are
//  iOS's own Settings for motlo;
//  whether the records sync through iCloud; and where motlo's privacy policy,
//  terms and support are.
//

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
    @State private var notificationsAllowed: Bool?

    private static let site = URL(string: "https://motlo.app")!

    var body: some View {
        NavigationStack {
            Form {
                Section("Vehicles") {
                    ForEach(vehicles) { vehicle in
                        Button { router.sheet = .vehicle(vehicle) } label: { vehicleRow(vehicle) }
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
                    LabeledContent("iCloud Sync") {
                        if sync == .iCloud { Text("On") } else { Text("Unavailable") }
                    }
                } footer: {
                    if sync == .iCloud {
                        Text("Your vehicles, records and files sync through your private iCloud account. motlo's developer can't see them.")
                    } else {
                        Text("iCloud sync couldn't be set up on this iPhone. Your records are kept on this iPhone only.")
                    }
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
            .pushDestinations()
            .task(id: scenePhase) { await readNotificationSettings() }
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
