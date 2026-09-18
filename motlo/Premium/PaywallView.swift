//
//  PaywallView.swift
//  motlo
//
//  The one upgrade screen, shown where a Pro feature is reached: a second vehicle,
//  the service history PDF, CSV export, the large widget, and Settings.
//

import StoreKit
import SwiftUI

struct PaywallView: View {
    @Environment(PremiumStore.self) private var premium
    @Environment(\.dismiss) private var dismiss
    @State private var plan = PremiumStore.Plan.yearly

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 28) {
                    header
                    features
                    plans
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
            }
            .safeAreaInset(edge: .bottom) { purchaseArea }
            .background(Color(.systemGroupedBackground))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
        }
        .task { await premium.loadProducts() }
        .onAppear { premium.outcome = nil }
        .onChange(of: premium.isPro) { _, isPro in
            if isPro { dismiss() }
        }
    }

    // MARK: - Content

    private var header: some View {
        VStack(spacing: 8) {
            Text(verbatim: "motlo Pro")
                .font(.largeTitle.weight(.bold))
                .fontDesign(.rounded)
            Text("Reminders, records and documents are always free. Pro is for more cars and more detail.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 8)
    }

    private var features: some View {
        VStack(alignment: .leading, spacing: 18) {
            Feature(systemImage: "car.2.fill", title: "Unlimited vehicles",
                    detail: "Keep every car in the household in one place.")
            Feature(systemImage: "doc.richtext.fill", title: "Service history PDF",
                    detail: "Show a buyer everything that was done, with dates and mileage.")
            Feature(systemImage: "calendar", title: "Large widget",
                    detail: "Everything coming up, on your Home Screen.")
            Feature(systemImage: "tablecells.fill", title: "CSV export",
                    detail: "Every record and expense in a spreadsheet.")
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 22, style: .continuous))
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
            VStack(spacing: 10) {
                ForEach(PremiumStore.Plan.allCases, id: \.self) { option in
                    if let product = premium.products[option] {
                        PlanRow(plan: option, product: product,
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
                    .font(.caption)
                    .foregroundStyle(.statusOverdue)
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

    /// Price, period and renewal, as App Review asks for next to the button.
    private var terms: String? {
        guard let price = premium.products[plan]?.displayPrice else { return nil }
        return switch plan {
        case .yearly:
            if let days = premium.trialDays {
                String(localized: "\(days) days free, then \(price) a year. Cancel anytime in Settings.")
            } else {
                String(localized: "\(price) a year. Renews automatically until you cancel in Settings.")
            }
        case .monthly: String(localized: "\(price) a month. Renews automatically until you cancel in Settings.")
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
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.semibold))
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }
}

private struct PlanRow: View {
    let plan: PremiumStore.Plan
    let product: Product
    let trialDays: Int?
    let isSelected: Bool
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            HStack(spacing: 14) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
                VStack(alignment: .leading, spacing: 2) {
                    Text(plan.title).font(.body.weight(.semibold))
                    if let trialDays {
                        Text("\(trialDays) days free").font(.subheadline).foregroundStyle(.tint)
                    }
                }
                Spacer()
                Text(price)
                    .font(.body.weight(.semibold))
                    .monospacedDigit()
            }
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.clear), lineWidth: 2)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var price: String {
        switch plan {
        case .yearly: String(localized: "\(product.displayPrice) / year")
        case .monthly: String(localized: "\(product.displayPrice) / month")
        case .lifetime: product.displayPrice
        }
    }
}

extension PremiumStore.Plan {
    var title: LocalizedStringResource {
        switch self {
        case .yearly: "Yearly"
        case .monthly: "Monthly"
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

extension URL {
    static let privacy = URL(string: "https://motlo.app/privacy")!
    static let terms = URL(string: "https://motlo.app/terms")!
    static let support = URL(string: "https://motlo.app/support")!
}
