//
//  PaywallView.swift
//  motlo
//
//  The one upgrade screen, shown where Pro is reached: after the onboarding,
//  a second vehicle, a vehicle kept read-only after Pro ended, the report, and
//  the Pro row in Settings. Light, like the onboarding: a wash of the brand
//  blue at the top with the Pro mark and what it is for, what Pro adds as
//  four lines, then the plans the App Store offers as cards to pick from (the
//  picked one edged in blue, a badge for a free trial). Under the button the price, the period and how it renews, as App
//  Review asks, with restore and the terms.
//

import StoreKit
import SwiftUI

struct PaywallView: View {
    /// Closes once Pro is on; otherwise whatever it stood in for takes its place.
    var closesOnUnlock = true

    @Environment(ProStore.self) private var pro
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var plan = ProStore.Plan.yearly
    @State private var appeared = false

    private static let site = URL(string: "https://motlo.app")!

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                features
                plans
            }
            .padding(.horizontal, 24)
            .padding(.top, 52)
            .padding(.bottom, 16)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(alignment: .top) {
            ZStack {
                LinearGradient(colors: [Color.brand.opacity(0.16), Color.brand.opacity(0)],
                               startPoint: .top, endPoint: .bottom)
                FloatingSymbols()
            }
            .frame(height: 380)
            .ignoresSafeArea()
        }
        .background(Color.surface)
        .safeAreaInset(edge: .bottom) { purchaseArea }
        // Top left, where the HIG puts a sheet's Close, as walti has it.
        .overlay(alignment: .topLeading) {
            CloseButton { dismiss() }
                .padding(.horizontal, 8)
        }
        .task {
            await pro.loadProducts()
            if pro.products[plan] == nil, let first = offered.first { plan = first }
        }
        .onAppear {
            pro.outcome = nil
            withAnimation(reduceMotion ? nil : .spring(duration: 0.7, bounce: 0.35)) { appeared = true }
        }
        .onChange(of: pro.isPro) { _, isPro in
            if isPro && closesOnUnlock { dismiss() }
        }
    }

    // MARK: - Content

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(Color.brand, in: .rect(cornerRadius: 14, style: .continuous))
                    .shadow(color: Color.brand.opacity(0.35), radius: 12, y: 6)
                    .scaleEffect(appeared ? 1 : 0.6)
                    .rotationEffect(.degrees(appeared ? 0 : -12))
                    .symbolEffect(.bounce, value: appeared)
                (Text(verbatim: "motlo ") + Text(verbatim: "Pro").foregroundStyle(Color.brand))
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(Color.ink)
            }
            Text("Your first car and everything for it is free. Pro is for every car in the household, on every iPhone.")
                .font(.subheadline)
                .foregroundStyle(Color.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var features: some View {
        VStack(alignment: .leading, spacing: 14) {
            Feature(systemImage: "car.2.fill", title: "Every car", detail: "As many vehicles as you have.")
            Feature(systemImage: "icloud.fill", title: "iCloud sync", detail: "On all your iPhones, in your own iCloud.")
            Feature(systemImage: "chart.bar.fill", title: "Reports", detail: "Yearly cost, cost per kilometre, fuel use.")
            Feature(systemImage: "square.and.arrow.up.fill", title: "Export",
                    detail: "A service history PDF and a spreadsheet.")
        }
    }

    /// The plans the App Store offers, in order.
    private var offered: [ProStore.Plan] {
        ProStore.Plan.allCases.filter { pro.products[$0] != nil }
    }

    @ViewBuilder
    private var plans: some View {
        if pro.productsUnavailable {
            VStack(spacing: 8) {
                Text("Prices couldn't be loaded.").foregroundStyle(Color.inkMuted)
                Button("Try Again") { Task { await pro.loadProducts() } }
            }
            .frame(maxWidth: .infinity, minHeight: 120)
        } else if offered.isEmpty {
            ProgressView().frame(maxWidth: .infinity, minHeight: 120)
        } else {
            VStack(spacing: 12) {
                ForEach(offered, id: \.self) { option in
                    if let product = pro.products[option] {
                        PlanRow(plan: option, product: product, trialDays: pro.trialDays[option],
                                isSelected: plan == option) {
                            withAnimation(reduceMotion ? nil : .snappy) { plan = option }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Purchase

    private var purchaseArea: some View {
        VStack(spacing: 10) {
            Button {
                Task { await pro.purchase(plan) }
            } label: {
                Group {
                    if pro.isWorking {
                        ProgressView().tint(.white)
                    } else if pro.trialDays[plan] != nil {
                        Text("Start Free Trial")
                    } else {
                        Text("Continue")
                    }
                }
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(Color.brand, in: .capsule)
                .contentShape(.capsule)
            }
            .buttonStyle(.plain)
            .disabled(pro.isWorking || pro.products[plan] == nil)

            if let terms {
                Text(terms)
                    .font(.caption)
                    .foregroundStyle(Color.inkMuted)
                    .multilineTextAlignment(.center)
            }
            if let outcome = pro.outcome {
                Text(outcome.message)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.ink)
                    .multilineTextAlignment(.center)
            }
            HStack(spacing: 16) {
                Button("Restore Purchases") { Task { await pro.restore() } }
                Link("Terms of Use", destination: Self.site.appending(path: "terms"))
                Link("Privacy Policy", destination: Self.site.appending(path: "privacy"))
            }
            .font(.caption)
            .tint(Color.inkMuted)
            .disabled(pro.isWorking)
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .padding(.bottom, 4)
        .background(Color.surface)
    }

    /// The price, the period and how it renews, under the button.
    private var terms: String? {
        guard let price = pro.products[plan]?.displayPrice else { return nil }
        return switch (plan, pro.trialDays[plan]) {
        case let (.yearly, days?): String(localized: "\(days) days free, then \(price) a year. Cancel anytime in Settings.")
        case (.yearly, nil): String(localized: "\(price) a year. Renews automatically until you cancel in Settings.")
        case (.lifetime, _): String(localized: "\(price) once. No subscription.")
        }
    }
}

/// What Pro adds: a blue symbol on its tint, a title and what it means.
private struct Feature: View {
    let systemImage: String
    let title: LocalizedStringKey
    let detail: LocalizedStringKey

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color.brand)
                .frame(width: 40, height: 40)
                .background(Color.brand.opacity(0.1), in: .rect(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline).foregroundStyle(Color.ink)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(Color.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// One plan to pick: its name and what it comes to, the price on the right,
/// edged and tinted blue when picked, with a badge for what sets it apart.
private struct PlanRow: View {
    let plan: ProStore.Plan
    let product: Product
    let trialDays: Int?
    let isSelected: Bool
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            HStack(spacing: 14) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(isSelected ? Color.brand : Color.ink.opacity(0.25))
                    .contentTransition(.symbolEffect(.replace))
                VStack(alignment: .leading, spacing: 2) {
                    Text(plan.title).font(.headline).foregroundStyle(Color.ink)
                    Text(detail).font(.footnote).foregroundStyle(Color.inkMuted)
                }
                Spacer(minLength: 8)
                Text(product.displayPrice)
                    .font(.headline)
                    .foregroundStyle(Color.ink)
                    .figure()
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 16)
            .padding(.vertical, 18)
            .background(isSelected ? Color.brand.opacity(0.07) : Color.canvas,
                        in: .rect(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(isSelected ? Color.brand : .clear, lineWidth: 2)
            }
            .overlay(alignment: .topTrailing) {
                if let badge {
                    Text(badge)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.brand, in: .capsule)
                        .offset(x: -14, y: -11)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// The free trial, while this account can take it.
    private var badge: String? {
        trialDays.map { String(localized: "\($0) days free") }
    }

    private var detail: String {
        switch plan {
        case .yearly: String(localized: "About \((product.price / 12).formatted(product.priceFormatStyle)) a month")
        case .lifetime: String(localized: "Once, no subscription")
        }
    }
}
