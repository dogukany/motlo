//
//  OnboardingView.swift
//  motlo
//
//  What motlo is, once, on the first launch: one light screen. At the top, on
//  a wash of the brand blue with faint symbols drifting in it, motlo's car
//  springs in; under it what motlo is for in a sentence and three short
//  lines, together in the middle, and one blue button. Nothing to page through. Then motlo Pro, which can be closed;
//  without Pro the app is whole for one car.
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
                Feature(systemImage: "creditcard.fill", title: "Every cost",
                        detail: "Fuel, service, insurance: see what your car really costs.", isShown: step >= 2)
                Feature(systemImage: "bell.fill", title: "Never miss a renewal",
                        detail: "motlo reminds you before your policy or inspection ends.", isShown: step >= 3)
                Feature(systemImage: "lock.fill", title: "Yours alone",
                        detail: "No account, no ads, no tracking.", isShown: step >= 4)
            }
            .padding(.top, 28)
            Spacer(minLength: 32)

            Button(action: start) {
                Text("Get Started")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(Color.brand, in: .capsule)
                    .contentShape(.capsule)
            }
            .buttonStyle(.plain)
            .padding(.bottom, 8)
            .rise(step >= 5)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(alignment: .top) {
            // The blue washes down into the white, with what motlo is about drifting in it.
            ZStack {
                LinearGradient(colors: [Color.brand.opacity(0.16), Color.brand.opacity(0)],
                               startPoint: .top, endPoint: .bottom)
                FloatingSymbols()
            }
            .frame(height: 480)
            .ignoresSafeArea()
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

/// One line of what motlo does: a blue symbol, a title and what it means.
private struct Feature: View {
    let systemImage: String
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    let isShown: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.brand)
                .frame(width: 40, height: 40)
                .background(Color.brand.opacity(0.1), in: .rect(cornerRadius: 12, style: .continuous))
                .symbolEffect(.bounce, value: isShown)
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
        .rise(isShown)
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
