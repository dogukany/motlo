//
//  SettingsView.swift
//  motlo
//
//  A small sheet from the Garage: Pro, where the data lives, and the legal
//  pages. Language comes from iOS Settings and distances from the region, so
//  neither has a switch here.
//

import CloudKit
import MotloData
import StoreKit
import SwiftUI

struct SettingsView: View {
    @Environment(PremiumStore.self) private var premium
    @Environment(\.syncState) private var syncState
    @Environment(\.dismiss) private var dismiss
    @State private var showingPaywall = false
    @State private var managingSubscription = false
    @State private var nothingRestored = false
    @State private var account: CKAccountStatus?

    var body: some View {
        NavigationStack {
            Form {
                Section { proRow }

                Section {
                    iCloudRow
                } header: {
                    Text(verbatim: "iCloud")
                } footer: {
                    iCloudFooter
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
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(isPresented: $showingPaywall) { PaywallView() }
            .manageSubscriptionsSheet(isPresented: $managingSubscription)
            .alert("No purchases to restore", isPresented: $nothingRestored) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("This Apple Account hasn't bought motlo Pro.")
            }
            .task(id: syncState) {
                guard syncState == .cloud else { return }
                account = try? await CKContainer(identifier: MotloStore.cloudKitContainer).accountStatus()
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
            if premium.activePlan == .yearly {
                Button("Manage Subscription") { managingSubscription = true }
            }
        } else {
            Button { showingPaywall = true } label: {
                HStack(spacing: 14) {
                    MascotBadge(size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: "motlo Pro").font(.body.weight(.semibold))
                        Text("Unlimited vehicles and iCloud sync.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .foregroundStyle(.primary)
        }
    }

    @ViewBuilder
    private var iCloudRow: some View {
        switch syncState {
        case .local:
            Button { showingPaywall = true } label: {
                LabeledContent {
                    Text("Sync with Pro").foregroundStyle(.tint)
                } label: {
                    Label("Only on this iPhone", systemImage: "iphone")
                }
            }
            .foregroundStyle(.primary)
        case .cloud:
            switch account {
            case .noAccount:
                Label("Not signed in to iCloud", systemImage: "exclamationmark.icloud")
            case .restricted, .temporarilyUnavailable, .couldNotDetermine:
                Label("iCloud isn't available right now", systemImage: "exclamationmark.icloud")
            default:
                Label("Syncing with iCloud", systemImage: "checkmark.icloud")
            }
        case .cloudFailed:
            Label("Couldn't connect to iCloud", systemImage: "exclamationmark.icloud")
        }
    }

    @ViewBuilder
    private var iCloudFooter: some View {
        switch syncState {
        case .local:
            Text("Your cars and expenses are kept on this iPhone. With Pro they sync through your own iCloud.")
        case .cloud:
            if account == .noAccount {
                Text("Sign in to iCloud in iOS Settings. Until then everything is kept on this iPhone.")
            } else {
                Text("Your cars and expenses are in your private iCloud. motlo can't see them.")
            }
        case .cloudFailed:
            Text("Everything is safe on this iPhone. motlo tries iCloud again the next time it opens.")
        }
    }

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? ""
        let build = info?["CFBundleVersion"] as? String ?? ""
        return "\(short) (\(build))"
    }
}
