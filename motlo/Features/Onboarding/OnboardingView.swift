//
//  OnboardingView.swift
//  motlo
//
//  What motlo is, once, on the first launch: one light screen, nothing to page
//  through. motlo's car springs in over the brand backdrop; under it what
//  motlo is for in a sentence and three lines coming in one after another,
//  and one blue button. Then motlo Pro, which can be closed: without Pro the
//  app is whole for one car.
//

import SwiftUI

struct OnboardingView: View {
    @Environment(ProStore.self) private var pro
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsPaywall = false
    /// How far the screen has come in: the pieces, then each line, then the button.
    @State private var step = 0

    var body: some View {
        if showsPaywall {
            PaywallView()
                .transition(.move(edge: .trailing))
        } else {
            welcome
                .transition(.move(edge: .leading))
        }
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 0) {
            // The car, the sentence and the lines sit together in the middle.
            Spacer(minLength: 24)
            mark
                .frame(maxWidth: .infinity)
                .padding(.bottom, 40)
            (Text("Everything your car costs, ") + Text("in one place.").foregroundStyle(Color.brand))
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(Color.ink)
                .fixedSize(horizontal: false, vertical: true)
                .rise(step >= 1)
            VStack(alignment: .leading, spacing: 20) {
                FeatureRow(systemImage: "creditcard.fill", title: "Every cost",
                           detail: "Fuel, service, insurance: see what your car really costs.", bounce: step >= 2)
                    .rise(step >= 2)
                FeatureRow(systemImage: "bell.fill", title: "Never miss a renewal",
                           detail: "motlo reminds you before your policy or inspection ends.", bounce: step >= 3)
                    .rise(step >= 3)
                FeatureRow(systemImage: "lock.fill", title: "Yours alone",
                           detail: "No account, no ads, no tracking.", bounce: step >= 4)
                    .rise(step >= 4)
            }
            .padding(.top, 28)
            Spacer(minLength: 32)

            Button("Get Started", action: start)
                .buttonStyle(.primary)
                .padding(.bottom, 8)
            .rise(step >= 5)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(alignment: .top) {
            BrandBackdrop().frame(height: 480).ignoresSafeArea()
        }
        .background(Color.surface)
        .task {
            // One part after another; all at once when motion is reduced.
            if reduceMotion {
                step = 5
                return
            }
            for next in 1...5 {
                try? await Task.sleep(for: .milliseconds(next == 1 ? 120 : 130))
                step = next
            }
        }
    }

    /// motlo's car on its blue, springing in and glowing.
    private var mark: some View {
        Image(systemName: "car.fill")
            .font(.system(size: 40, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 96, height: 96)
            .background(Color.brand, in: .rect(cornerRadius: 28, style: .continuous))
            .shadow(color: Color.brand.opacity(0.4), radius: 24, y: 12)
            .symbolEffect(.bounce, value: step >= 1)
            .scaleEffect(step >= 1 ? 1 : 0.5)
            .rotationEffect(.degrees(step >= 1 ? 0 : -15))
            .opacity(step >= 1 ? 1 : 0)
            .animation(.spring(duration: 0.7, bounce: 0.45), value: step >= 1)
            .accessibilityHidden(true)
    }

    private func start() {
        if pro.isPro {
            dismiss()
        } else {
            withAnimation(reduceMotion ? nil : .smooth) { showsPaywall = true }
        }
    }
}

private extension View {
    /// Comes up into place once it is shown.
    func rise(_ isShown: Bool) -> some View {
        opacity(isShown ? 1 : 0)
            .offset(y: isShown ? 0 : 16)
            .animation(.smooth(duration: 0.6), value: isShown)
    }
}
