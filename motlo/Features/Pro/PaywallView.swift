//
//  PaywallView.swift
//  motlo
//
//  The one upgrade screen, shown where Pro is reached: a second vehicle, a
//  vehicle kept read-only after Pro ended, the report, and the Pro row in
//  Settings. What
//  Pro adds on a white card, the plans the App Store offers as rows to pick
//  from, and under the button the price, the period and how it renews, as
//  App Review asks, with restore and the terms. In the app's own grey and
//  blue; no mascot, no gradient.
//

import StoreKit
import SwiftUI

struct PaywallView: View {
    /// Closes once Pro is on; otherwise whatever it stood in for takes its place.
    var closesOnUnlock = true

    @Environment(ProStore.self) private var pro
    @Environment(\.dismiss) private var dismiss
    @State private var plan = ProStore.Plan.yearly

    private static let site = URL(string: "https://motlo.app")!

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    header
                    features
                    plans
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(Color.canvas)
            .safeAreaInset(edge: .bottom) { purchaseArea }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark", role: .cancel) { dismiss() }
                }
            }
        }
        .task {
            await pro.loadProducts()
            if pro.products[plan] == nil, let first = offered.first { plan = first }
        }
        .onAppear { pro.outcome = nil }
        .onChange(of: pro.isPro) { _, isPro in
            if isPro && closesOnUnlock { dismiss() }
        }
    }

    // MARK: - Content

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: "motlo Pro")
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(Color.ink)
            Text("Your first car and everything for it is free. Pro is for every car in the household, on every iPhone.")
                .font(.subheadline)
                .foregroundStyle(Color.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var features: some View {
        VStack(spacing: 0) {
            Feature(systemImage: "car.2", title: "Every car",
                    detail: "Add as many vehicles as you have, each with its own records and papers.")
            Rectangle().fill(Color.hairline).frame(height: 0.5).padding(.leading, 64)
            Feature(systemImage: "icloud", title: "iCloud sync",
                    detail: "Your records and files on all your iPhones, in your own private iCloud.")
            Rectangle().fill(Color.hairline).frame(height: 0.5).padding(.leading, 64)
            Feature(systemImage: "chart.bar", title: "Reports",
                    detail: "What each year cost, by category and per kilometre, and how much fuel it burns.")
            Rectangle().fill(Color.hairline).frame(height: 0.5).padding(.leading, 64)
            Feature(systemImage: "square.and.arrow.up", title: "Export",
                    detail: "A service history PDF to hand on with the car, or a spreadsheet of every record.")
        }
        .background(Color.surface, in: .rect(cornerRadius: 16, style: .continuous))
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
            VStack(spacing: 10) {
                ForEach(offered, id: \.self) { option in
                    if let product = pro.products[option] {
                        PlanRow(plan: option, product: product, trialDays: pro.trialDays[option],
                                isSelected: plan == option) { plan = option }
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
                        ProgressView()
                    } else if pro.trialDays[plan] != nil {
                        Text("Start Free Trial")
                    } else {
                        Text("Continue")
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .emptyStateAction()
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
            .disabled(pro.isWorking)
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 4)
        .background(Color.canvas)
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

private struct Feature: View {
    let systemImage: String
    let title: LocalizedStringKey
    let detail: LocalizedStringKey

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            RowIcon(systemName: systemImage)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Color.ink)
                Text(detail).font(.footnote).foregroundStyle(Color.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
    }
}

/// One plan to pick: its name and what it comes to, the price on the right,
/// a blue edge when picked.
private struct PlanRow: View {
    let plan: ProStore.Plan
    let product: Product
    let trialDays: Int?
    let isSelected: Bool
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            HStack(spacing: 12) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Color.brand : Color.inkMuted)
                VStack(alignment: .leading, spacing: 2) {
                    Text(plan.title).font(.subheadline.weight(.semibold)).foregroundStyle(Color.ink)
                    Text(detail).font(.footnote)
                        .foregroundStyle(trialDays != nil ? Color.brand : Color.inkMuted)
                }
                Spacer(minLength: 8)
                Text(product.displayPrice)
                    .font(.headline)
                    .foregroundStyle(Color.ink)
                    .figure()
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(16)
            .background(Color.surface, in: .rect(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(isSelected ? Color.brand : .clear, lineWidth: 2)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var detail: String {
        if let trialDays { return String(localized: "\(trialDays) days free") }
        return switch plan {
        case .yearly: String(localized: "About \((product.price / 12).formatted(product.priceFormatStyle)) a month")
        case .lifetime: String(localized: "Once, no subscription")
        }
    }
}
