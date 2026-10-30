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
        NavigationStack {
            // One screen, never scrolled: where it doesn't fit (a small
            // iPhone, large text) the features drop their second line.
            VStack(spacing: 0) {
                ViewThatFits(in: .vertical) {
                    content(showsDetails: true)
                    content(showsDetails: false)
                }
                .frame(maxHeight: .infinity, alignment: .top)
                // Always whole: the features give way, never the prices.
                purchaseArea.fixedSize(horizontal: false, vertical: true)
            }
            .background(alignment: .top) {
                BrandBackdrop().frame(height: 380).ignoresSafeArea()
            }
            .background(Color.surface)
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
        .onAppear {
            pro.outcome = nil
            withAnimation(reduceMotion ? nil : .spring(duration: 0.7, bounce: 0.35)) { appeared = true }
        }
        .onChange(of: pro.isPro) { _, isPro in
            if isPro { Haptics.success() }
            if isPro && closesOnUnlock { dismiss() }
        }
    }

    // MARK: - Content

    private func content(showsDetails: Bool) -> some View {
        VStack(alignment: .leading, spacing: 24) {
            header
            features(showsDetails: showsDetails)
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
    }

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
            Text("Your first car and all its records are free. Pro is for every car in the household.")
                .font(.subheadline)
                .foregroundStyle(Color.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func features(showsDetails: Bool) -> some View {
        VStack(alignment: .leading, spacing: showsDetails ? 14 : 10) {
            FeatureRow(systemImage: "car.2.fill", title: "Every car",
                       detail: showsDetails ? "As many vehicles as you have." : nil)
            FeatureRow(systemImage: "bell.fill", title: "Every reminder",
                       detail: showsDetails ? "More than three at a time, for every car." : nil)
            FeatureRow(systemImage: "chart.bar.fill", title: "Reports",
                       detail: showsDetails ? "Yearly cost, cost per distance driven, by category." : nil)
            FeatureRow(systemImage: "square.and.arrow.up.fill", title: "Export",
                       detail: showsDetails ? "A service history PDF and a spreadsheet." : nil)
        }
    }

    private var offered: [ProStore.Plan] {
        ProStore.Plan.allCases.filter { pro.products[$0] != nil }
    }

    // MARK: - Purchase

    /// Nothing in it moves when another plan is picked: the button and the
    /// terms are as large as their longest wording (tentti's paywall).
    private var purchaseArea: some View {
        VStack(spacing: 10) {
            plans
            Button {
                Task { await pro.purchase(plan) }
            } label: {
                ZStack {
                    ForEach(ProStore.Plan.allCases, id: \.self) { callToAction(for: $0).hidden() }
                    callToAction(for: plan).opacity(pro.isWorking ? 0 : 1)
                    if pro.isWorking { ProgressView().tint(.white) }
                }
            }
            .buttonStyle(.primary)
            .disabled(pro.isWorking || pro.products[plan] == nil)
            .padding(.top, 4)

            ZStack {
                ForEach(ProStore.Plan.allCases, id: \.self) { Text(verbatim: terms(for: $0) ?? " ").hidden() }
                Text(verbatim: terms(for: plan) ?? " ")
            }
            .font(.caption)
            .foregroundStyle(Color.inkMuted)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)

            if let outcome = pro.outcome {
                Text(outcome.message)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.ink)
                    .multilineTextAlignment(.center)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) { restoreButton; Text(verbatim: "·"); legalLinks }
                VStack(spacing: 4) { restoreButton; legalLinks }
            }
            .lineLimit(1)
            .font(.caption.weight(.medium))
            .foregroundStyle(Color.inkMuted)
            .tint(Color.inkMuted)
            .disabled(pro.isWorking)
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .padding(.bottom, 4)
        .background(Color.surface)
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
            VStack(spacing: 8) {
                ForEach(offered, id: \.self) { option in
                    if let product = pro.products[option] {
                        PlanRow(plan: option, product: product, trialDays: pro.trialDays[option],
                                isSelected: plan == option) { plan = option }
                    }
                }
            }
            .sensoryFeedback(.selection, trigger: plan)
        }
    }

    private var restoreButton: some View {
        Button("Restore Purchases") { Task { await pro.restore() } }
    }

    private var legalLinks: some View {
        HStack(spacing: 6) {
            Link("Terms of Use", destination: Self.site.appending(path: "terms"))
            Text(verbatim: "·")
            Link("Privacy Policy", destination: Self.site.appending(path: "privacy"))
        }
    }

    private func callToAction(for plan: ProStore.Plan) -> Text {
        if plan == .yearly, pro.trialDays[plan] != nil { return Text("Start Free Trial") }
        return Text("Continue")
    }

    private func terms(for plan: ProStore.Plan) -> String? {
        guard let price = pro.products[plan]?.displayPrice else { return nil }
        return switch (plan, pro.trialDays[plan]) {
        case let (.yearly, days?): String(localized: "\(days) days free, then \(price) a year. Cancel anytime in Settings.")
        case (.yearly, nil): String(localized: "\(price) a year. Renews automatically until you cancel in Settings.")
        case (.lifetime, _): String(localized: "\(price) once. No subscription.")
        }
    }
}

private struct PlanRow: View {
    let plan: ProStore.Plan
    let product: Product
    let trialDays: Int?
    let isSelected: Bool
    let select: () -> Void

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 18, style: .continuous) }

    var body: some View {
        Button(action: select) {
            HStack(spacing: 14) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(isSelected ? Color.brand : Color.ink.opacity(0.25))
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(plan.title).font(.headline).foregroundStyle(Color.ink)
                        if let badge {
                            Text(badge)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Color.brand, in: .capsule)
                        }
                    }
                    Text(detail).font(.footnote).foregroundStyle(Color.inkMuted)
                }
                Spacer(minLength: 8)
                Text(product.displayPrice)
                    .font(.headline)
                    .foregroundStyle(Color.ink)
                    .figure()
            }
            .lineLimit(1)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(isSelected ? Color.brand.opacity(0.07) : Color.canvas, in: shape)
            .overlay { shape.strokeBorder(isSelected ? Color.brand : .clear, lineWidth: 2) }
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
