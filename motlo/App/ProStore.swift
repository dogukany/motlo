//
//  ProStore.swift
//  motlo
//
//  motlo Pro with StoreKit 2: a yearly subscription (a week free while the
//  account can take it) or a one-time lifetime unlock, as they are set up in
//  App Store Connect; either unlocks Pro. Pro lifts the one-vehicle limit
//  (`FreePlan`) and turns on iCloud sync (`MotloStore`). Plans the App Store
//  does not offer are simply not shown. The last known state is kept so the
//  right store opens on the first frame, before the App Store answers.
//

import Foundation
import Observation
import StoreKit

@MainActor
@Observable
final class ProStore {
    enum Plan: String, CaseIterable {
        case yearly = "com.motlo.app.pro.yearly"
        case lifetime = "com.motlo.app.pro.lifetime"
    }

    /// What the paywall says after an attempt.
    enum Outcome {
        case pending, failed, unavailable, nothingToRestore
    }

    private(set) var isPro: Bool
    /// The plan that unlocks Pro, when known.
    private(set) var activePlan: Plan?
    private(set) var products: [Plan: Product] = [:]
    /// The App Store gave no products: offline, or not set up yet.
    private(set) var productsUnavailable = false
    /// A subscription's free trial, while this Apple Account can still take it.
    private(set) var trialDays: [Plan: Int] = [:]
    /// A purchase or restore is in flight.
    private(set) var isWorking = false
    var outcome: Outcome?

    /// The one listener for transactions that arrive on their own.
    @ObservationIgnored private var updates: Task<Void, Never>?

    #if DEBUG
    /// Launching with `--pro` unlocks Pro without a purchase, to try it in the simulator.
    private static let forcesPro = CommandLine.arguments.contains("--pro")
    #else
    private static let forcesPro = false
    #endif

    init() {
        isPro = UserDefaults.standard.bool(forKey: PreferenceKey.isPro) || Self.forcesPro
    }

    /// Called once at launch. Listens for transactions that arrive on their own
    /// (renewals, Ask to Buy, purchases on another device, refunds) and checks
    /// what is owned.
    func start() async {
        // The scene may run its task again; one listener is enough.
        guard updates == nil else { return }
        updates = Task {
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
        for (plan, product) in products {
            if let offer = product.subscription?.introductoryOffer, offer.paymentMode == .freeTrial,
               await product.subscription?.isEligibleForIntroOffer == true {
                trialDays[plan] = offer.period.days
            }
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

    /// Asks the App Store for this account's purchases.
    func restore() async {
        isWorking = true
        defer { isWorking = false }
        try? await AppStore.sync()
        await refresh()
        if !isPro { outcome = .nothingToRestore }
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
        UserDefaults.standard.set(plan != nil, forKey: PreferenceKey.isPro)
    }
}

extension ProStore.Plan {
    var title: LocalizedStringResource {
        switch self {
        case .yearly: "Yearly"
        case .lifetime: "Lifetime"
        }
    }
}

extension ProStore.Outcome {
    var message: LocalizedStringResource {
        switch self {
        case .pending: "Waiting for approval. Pro unlocks as soon as the purchase goes through."
        case .failed: "The purchase didn't go through. Try again."
        case .unavailable: "The App Store can't be reached right now. Try again later."
        case .nothingToRestore: "No Pro purchase was found for this Apple Account."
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
