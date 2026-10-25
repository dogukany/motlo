//
//  BrandBackdrop.swift
//  motlo
//
//  The top of the onboarding and of motlo Pro: a wash of the brand blue
//  fading into the page, and in it a faint field of what motlo is about (a
//  car, fuel, a wrench, a policy's shield, a reminder's bell, the odometer,
//  parking), scattered and drifting slowly. Still when motion is reduced.
//

import SwiftUI

struct BrandBackdrop: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    /// Where each symbol sits (0 to 1 across and down), how large, how
    /// tilted, how far and how slowly it drifts.
    private struct Item {
        let symbol: String
        let x: CGFloat
        let y: CGFloat
        let size: CGFloat
        let angle: Double
        let drift: CGFloat
        let duration: Double
    }

    private static let items: [Item] = [
        Item(symbol: "car.fill", x: 0.12, y: 0.16, size: 34, angle: -12, drift: 8, duration: 3.2),
        Item(symbol: "fuelpump.fill", x: 0.42, y: 0.08, size: 24, angle: 10, drift: 6, duration: 2.8),
        Item(symbol: "wrench.and.screwdriver.fill", x: 0.80, y: 0.14, size: 30, angle: 14, drift: 7, duration: 3.6),
        Item(symbol: "shield.fill", x: 0.92, y: 0.40, size: 22, angle: -8, drift: 5, duration: 2.6),
        Item(symbol: "bell.fill", x: 0.06, y: 0.46, size: 24, angle: 16, drift: 6, duration: 3.0),
        Item(symbol: "gauge.with.dots.needle.33percent", x: 0.28, y: 0.34, size: 20, angle: 0, drift: 5, duration: 3.4),
        Item(symbol: "parkingsign.circle.fill", x: 0.66, y: 0.30, size: 26, angle: -14, drift: 7, duration: 2.9),
        Item(symbol: "creditcard.fill", x: 0.20, y: 0.66, size: 22, angle: 8, drift: 5, duration: 3.3),
        Item(symbol: "road.lanes", x: 0.84, y: 0.62, size: 24, angle: -6, drift: 6, duration: 3.1),
        Item(symbol: "drop.fill", x: 0.56, y: 0.56, size: 16, angle: 0, drift: 4, duration: 2.7),
        Item(symbol: "checkmark.seal.fill", x: 0.40, y: 0.78, size: 20, angle: 12, drift: 5, duration: 3.5),
        Item(symbol: "bolt.car.fill", x: 0.72, y: 0.82, size: 22, angle: -10, drift: 6, duration: 3.0),
    ]

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color.brand.opacity(0.16), Color.brand.opacity(0)],
                           startPoint: .top, endPoint: .bottom)
            symbols
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { appeared = true }
    }

    private var symbols: some View {
        GeometryReader { geometry in
            ForEach(Self.items.indices, id: \.self) { index in
                let item = Self.items[index]
                Image(systemName: item.symbol)
                    .font(.system(size: item.size, weight: .semibold))
                    .foregroundStyle(Color.brand.opacity(0.14))
                    .rotationEffect(.degrees(item.angle))
                    .phaseAnimator(reduceMotion ? [false] : [false, true]) { symbol, isUp in
                        symbol
                            .offset(y: isUp ? -item.drift : item.drift)
                            .rotationEffect(.degrees(isUp ? 4 : -4))
                    } animation: { _ in .easeInOut(duration: item.duration) }
                    .scaleEffect(appeared ? 1 : 0.4)
                    .opacity(appeared ? 1 : 0)
                    .animation(.spring(duration: 0.8, bounce: 0.4).delay(Double(index) * 0.04), value: appeared)
                    .position(x: item.x * geometry.size.width, y: item.y * geometry.size.height)
            }
        }
        .mask(LinearGradient(colors: [.black, .black, .clear], startPoint: .top, endPoint: .bottom))
    }
}
