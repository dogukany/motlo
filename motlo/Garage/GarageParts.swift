//
//  GarageParts.swift
//  motlo
//
//  The pieces the Garage is drawn from: the buttons in its blue bar, the
//  measurement that hands the vehicle's name over to the bar, and the year's
//  breakdown card.
//

import MotloDomain
import SwiftUI

/// True once the hero's name has scrolled under the bar.
struct NameHiddenKey: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

/// The bar is solid blue, so the content passing under it needs no edge effect;
/// iOS 26's would also turn the status bar dark over the blue.
struct PlainTopEdge: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.scrollEdgeEffectHidden(true, for: .top)
        } else {
            content
        }
    }
}

/// A round button on the blue bar: glassy white, or solid white for the main action.
struct BarButton: View {
    let systemImage: String
    let label: LocalizedStringKey
    var prominent = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(prominent ? Color.brand : .white)
                .frame(width: 36, height: 36)
                .background(prominent ? AnyShapeStyle(.white) : AnyShapeStyle(.white.opacity(0.2)), in: .circle)
        }
        .accessibilityLabel(Text(label))
    }
}

/// The year so far: its total, one stacked bar in greys, and the categories under it.
struct YearCard: View {
    let shares: [CategoryShare]
    let currency: String

    private var total: Int { shares.reduce(0) { $0 + $1.amountMinor } }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(Money.format(total, currency: currency))
                .font(.title2.weight(.semibold))
                .figure()
            ShareBar(shares: shares, total: total)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible())], alignment: .leading, spacing: 8) {
                ForEach(Array(shares.enumerated()), id: \.element.category) { index, share in
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 2).fill(ShareBar.shade(index)).frame(width: 8, height: 8)
                        Text(share.category.title).foregroundStyle(.secondary)
                        Spacer(minLength: 4)
                        Text(Money.format(share.amountMinor, currency: currency)).figure()
                    }
                    .font(.footnote)
                    .lineLimit(1)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ShareBar: View {
    let shares: [CategoryShare]
    let total: Int

    /// Darkest for the largest; colour stays for actions and warnings.
    static func shade(_ index: Int) -> Color {
        [Color.primary, .primary.opacity(0.6), .primary.opacity(0.35), .primary.opacity(0.15)][min(index, 3)]
    }

    var body: some View {
        GeometryReader { proxy in
            let gaps = CGFloat(max(shares.count - 1, 0)) * 2
            HStack(spacing: 2) {
                ForEach(Array(shares.enumerated()), id: \.element.category) { index, share in
                    Self.shade(index)
                        .frame(width: (proxy.size.width - gaps) * CGFloat(share.amountMinor) / CGFloat(max(total, 1)))
                }
            }
        }
        .frame(height: 8)
        .clipShape(.capsule)
        .accessibilityHidden(true)
    }
}
