//
//  SettingsView.swift
//  motlo
//
//  When reminders arrive, Pro, the app's language and the legal pages.
//

import StoreKit
import SwiftUI
import UserNotifications

struct SettingsView: View {
    @Environment(PremiumStore.self) private var premium
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    /// Minutes after midnight; read when reminders are scheduled.
    @AppStorage("reminderMinutes") private var reminderMinutes = 9 * 60
    @AppStorage("distanceUnit") private var distance = DistanceSetting.automatic
    @State private var notificationsOff = false
    @State private var showingPaywall = false
    @State private var managingSubscription = false
    @State private var nothingRestored = false

    var body: some View {
        NavigationStack {
            Form {
                Section { proRow }

                Section {
                    DatePicker("Reminder time", selection: reminderTime, displayedComponents: .hourAndMinute)
                    if notificationsOff {
                        Button("Turn On Notifications") {
                            openURL(URL(string: UIApplication.openNotificationSettingsURLString)!)
                        }
                    }
                } header: {
                    Text("Reminders")
                } footer: {
                    if notificationsOff {
                        Text("Notifications are off, so motlo can't remind you.")
                    } else {
                        Text("motlo reminds you 30, 7 and 1 days before a date, and on the day itself.")
                    }
                }

                Section {
                    Picker("Distance", selection: $distance) {
                        ForEach(DistanceSetting.allCases) { Text($0.title).tag($0) }
                    }
                } footer: {
                    Text("Left automatic, motlo follows your region. Distances are stored the same way either way.")
                }

                Section {
                    Button { openURL(URL(string: UIApplication.openSettingsURLString)!) } label: {
                        LabeledContent("Language", value: language)
                    }
                    .foregroundStyle(.primary)
                } footer: {
                    Text("motlo uses the language chosen for it in iOS Settings.")
                }

                Section {
                    Button("Restore Purchases") {
                        Task { nothingRestored = await !premium.restore() }
                    }
                    .disabled(premium.isWorking)
                    Link("Support", destination: .support)
                    Link("Privacy Policy", destination: .privacy)
                    Link("Terms of Use", destination: .terms)
                } footer: {
                    Text(verbatim: "motlo \(version)")
                }
            }
            .navigationTitle("Settings")
            .sheet(isPresented: $showingPaywall) { PaywallView() }
            .manageSubscriptionsSheet(isPresented: $managingSubscription)
            .alert("No purchases to restore", isPresented: $nothingRestored) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("This Apple Account hasn't bought motlo Pro.")
            }
            // Again when coming back from iOS Settings.
            .task(id: scenePhase) {
                notificationsOff = await UNUserNotificationCenter.current()
                    .notificationSettings().authorizationStatus == .denied
            }
        }
    }

    @ViewBuilder
    private var proRow: some View {
        if premium.isPro {
            LabeledContent {
                if let plan = premium.activePlan { Text(plan.title) }
            } label: {
                Label { Text(verbatim: "motlo Pro") } icon: { Image(systemName: "checkmark.seal.fill") }
            }
            if premium.activePlan != .lifetime {
                Button("Manage Subscription") { managingSubscription = true }
            }
        } else {
            Button { showingPaywall = true } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: "motlo Pro").font(.body.weight(.semibold))
                    Text("Unlimited vehicles, service history PDF and CSV export.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .foregroundStyle(.primary)
        }
    }

    private var reminderTime: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: reminderMinutes / 60, minute: reminderMinutes % 60,
                                  second: 0, of: .now) ?? .now
        } set: { date in
            let time = Calendar.current.dateComponents([.hour, .minute], from: date)
            reminderMinutes = (time.hour ?? 9) * 60 + (time.minute ?? 0)
        }
    }

    private var language: String {
        let code = Bundle.main.preferredLocalizations.first ?? "en"
        return Locale.current.localizedString(forLanguageCode: code)?.capitalized(with: .current) ?? code
    }

    private var version: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] as? String ?? "") (\(info?["CFBundleVersion"] as? String ?? ""))"
    }
}
