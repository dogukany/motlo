//
//  PremiumStore.swift
//  motlo
//
//  motlo Pro with StoreKit 2: a yearly subscription with a week's free trial and
//  a one-time lifetime unlock; either unlocks Pro. Pro lifts the one-vehicle
//  limit (see `FreePlan`) and turns on iCloud sync (see `SyncPolicy`). The last
//  known state is kept so the right store opens on the first frame, before the
//  App Store answers.
//

import Foundation
import Observation
import StoreKit

@MainActor
@Observable
final class PremiumStore {
    enum Plan: String, CaseIterable {
        case yearly = "com.motlo.app.pro.yearly"
        case lifetime = "com.motlo.app.pro.lifetime"
    }

    /// What the paywall says after an attempt.
    enum Outcome {
        case pending, failed, unavailable
    }

    private(set) var isPro: Bool
    /// The plan that unlocks Pro, when known.
    private(set) var activePlan: Plan?
    private(set) var products: [Plan: Product] = [:]
    /// The App Store gave no products: offline, or not set up yet.
    private(set) var productsUnavailable = false
    /// The yearly plan's free trial, while this Apple Account can still take it.
    private(set) var trialDays: Int?
    /// A purchase or restore is in flight.
    private(set) var isWorking = false
    var outcome: Outcome?

    #if DEBUG
    /// Launching with `-motloPro` unlocks Pro without a purchase, to try Pro in the simulator.
    private static let forcesPro = CommandLine.arguments.contains("-motloPro")
    #else
    private static let forcesPro = false
    #endif

    init() {
        isPro = UserDefaults.standard.bool(forKey: "isPro") || Self.forcesPro
    }

    /// Called once at launch. Listens for transactions that arrive on their own
    /// (renewals, Ask to Buy, purchases on another device) and checks what is owned.
    func start() async {
        Task {
            for await result in Transaction.updates {
                await result.unsafePayloadValue.finish()
                await refresh()
            }
        }
        await refresh()
    }

    func loadProducts() async {
        guard products.isEmpty else { return }
        let loaded = (try? await Product.products(for: Plan.allCases.map(\.rawValue))) ?? []
        productsUnavailable = loaded.isEmpty
        products = Dictionary(uniqueKeysWithValues: loaded.compactMap { product in
            Plan(rawValue: product.id).map { ($0, product) }
        })
        if let yearly = products[.yearly], let offer = yearly.subscription?.introductoryOffer,
           await yearly.subscription?.isEligibleForIntroOffer == true {
            trialDays = offer.period.days
        }
    }

    func purchase(_ plan: Plan) async {
        guard let product = products[plan] else {
            outcome = .unavailable
            return
        }
        isWorking = true
        defer { isWorking = false }
        do {
            switch try await product.purchase() {
            case let .success(result):
                // Finished either way so it doesn't come back on every launch;
                // only a verified one unlocks.
                await result.unsafePayloadValue.finish()
                if case .unverified = result {
                    outcome = .failed
                } else {
                    await refresh()
                }
            case .pending:
                outcome = .pending
            case .userCancelled:
                break
            @unknown default:
                outcome = .failed
            }
        } catch {
            outcome = .failed
        }
    }

    /// Asks the App Store for this account's purchases; true when Pro is unlocked.
    @discardableResult
    func restore() async -> Bool {
        isWorking = true
        defer { isWorking = false }
        try? await AppStore.sync()
        await refresh()
        return isPro
    }

    private func refresh() async {
        var plan: Plan?
        for await result in Transaction.currentEntitlements {
            guard case let .verified(transaction) = result, transaction.revocationDate == nil,
                  let owned = Plan(rawValue: transaction.productID) else { continue }
            // Lifetime wins over a subscription bought before it.
            if plan != .lifetime { plan = owned }
        }
        activePlan = plan
        isPro = plan != nil || Self.forcesPro
        UserDefaults.standard.set(plan != nil, forKey: "isPro")
    }
}

extension PremiumStore.Plan {
    var title: LocalizedStringResource {
        switch self {
        case .yearly: "Yearly"
        case .lifetime: "Lifetime"
        }
    }
}

extension PremiumStore.Outcome {
    var message: LocalizedStringResource {
        switch self {
        case .pending: "Waiting for approval. Pro unlocks as soon as the purchase goes through."
        case .failed: "The purchase didn't go through. Please try again."
        case .unavailable: "The App Store can't be reached right now. Please try again later."
        }
    }
}

extension Product.SubscriptionPeriod {
    var days: Int {
        switch unit {
        case .day: value
        case .week: value * 7
        case .month: value * 30
        case .year: value * 365
        @unknown default: value
        }
    }
}
