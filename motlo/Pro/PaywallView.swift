//
//  PaywallView.swift
//  motlo
//
//  The one upgrade screen, shown where Pro is reached: a second vehicle, a
//  locked vehicle, and the Pro and iCloud rows in Settings. Price, period and
//  renewal sit right under the button, as App Review asks.
//

import StoreKit
import SwiftUI

struct PaywallView: View {
    @Environment(PremiumStore.self) private var premium
    @Environment(\.dismiss) private var dismiss
    @State private var plan = PremiumStore.Plan.yearly

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                VStack(spacing: 22) {
                    features
                    plans
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 22)
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color.canvas)
        .overlay(alignment: .topTrailing) { closeButton }
        .safeAreaInset(edge: .bottom) { purchaseArea }
        .task { await premium.loadProducts() }
        .onAppear { premium.outcome = nil }
        .onChange(of: premium.isPro) { _, isPro in
            if isPro { dismiss() }
        }
    }

    // MARK: - Content

    private var header: some View {
        VStack(spacing: 6) {
            Image("Mascot")
                .resizable()
                .scaledToFit()
                .frame(width: 128)
                .accessibilityHidden(true)
            Text(verbatim: "motlo Pro")
                .font(.largeTitle.weight(.heavy))
            Text("Your first car and its expenses are always free. Pro is for every car in the household, on every device.")
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(0.9))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 28)
        .padding(.top, 40)
        .padding(.bottom, 28)
        .frame(maxWidth: .infinity)
        .background(LinearGradient.brand)
    }

    private var closeButton: some View {
        Button { dismiss() } label: {
            Image(systemName: "xmark")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(.white.opacity(0.22), in: .circle)
        }
        .accessibilityLabel(Text("Close"))
        .padding(16)
    }

    private var features: some View {
        VStack(spacing: 0) {
            Feature(systemImage: "car.2", title: "Unlimited vehicles",
                    detail: "Every car in the household in one place.")
            Divider().padding(.leading, 52)
            Feature(systemImage: "icloud", title: "iCloud sync",
                    detail: "Your cars and expenses on all your iPhones, in your own iCloud.")
        }
        .background(Color.surface, in: .rect(cornerRadius: 16, style: .continuous))
    }

    @ViewBuilder
    private var plans: some View {
        if premium.productsUnavailable {
            VStack(spacing: 8) {
                Text("Prices couldn't be loaded.").foregroundStyle(.secondary)
                Button("Try Again") { Task { await premium.loadProducts() } }
            }
            .frame(height: 120)
        } else if premium.products.isEmpty {
            ProgressView().frame(height: 120)
        } else {
            HStack(spacing: 10) {
                ForEach(PremiumStore.Plan.allCases, id: \.self) { option in
                    if let product = premium.products[option] {
                        PlanCard(plan: option, product: product,
                                 trialDays: option == .yearly ? premium.trialDays : nil,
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
                Task { await premium.purchase(plan) }
            } label: {
                Group {
                    if premium.isWorking {
                        ProgressView()
                    } else if plan == .yearly, premium.trialDays != nil {
                        Text("Start Free Trial")
                    } else {
                        Text("Continue")
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .disabled(premium.isWorking || premium.products[plan] == nil)

            if let terms {
                Text(terms)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            if let outcome = premium.outcome {
                Text(outcome.message)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            HStack(spacing: 16) {
                Button("Restore Purchases") { Task { await premium.restore() } }
                Link("Terms of Use", destination: .terms)
                Link("Privacy Policy", destination: .privacy)
            }
            .font(.caption)
            .disabled(premium.isWorking)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .background(.bar)
    }

    private var terms: String? {
        guard let price = premium.products[plan]?.displayPrice else { return nil }
        return switch plan {
        case .yearly:
            if let days = premium.trialDays {
                String(localized: "\(days) days free, then \(price) a year. Cancel anytime in Settings.")
            } else {
                String(localized: "\(price) a year. Renews automatically until you cancel in Settings.")
            }
        case .lifetime: String(localized: "\(price) once. No subscription.")
        }
    }
}

private struct Feature: View {
    let systemImage: String
    let title: LocalizedStringKey
    let detail: LocalizedStringKey

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(.tint)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold))
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
    }
}

private struct PlanCard: View {
    let plan: PremiumStore.Plan
    let product: Product
    let trialDays: Int?
    let isSelected: Bool
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            VStack(alignment: .leading, spacing: 4) {
                Text(plan.title).font(.subheadline.weight(.semibold))
                Text(badge)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(trialDays != nil ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                Text(product.displayPrice)
                    .font(.title3.weight(.bold))
                    .figure()
                    .padding(.top, 6)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Color.surface, in: .rect(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(Color(.separator)),
                                  lineWidth: isSelected ? 2 : 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var badge: String {
        switch plan {
        case .yearly:
            if let trialDays { String(localized: "\(trialDays) days free") } else { String(localized: "Billed yearly") }
        case .lifetime: String(localized: "One-time")
        }
    }

    private var detail: String {
        switch plan {
        case .yearly:
            String(localized: "about \((product.price / 12).formatted(product.priceFormatStyle)) a month")
        case .lifetime:
            String(localized: "No subscription")
        }
    }
}
