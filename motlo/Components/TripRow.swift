//
//  TripRow.swift
//  motlo
//
//  A trip in a list, the same on every screen: its name or route, when and
//  how far, and on the right what it cost.
//

import SwiftUI

/// A trip: its name or route, when and how far, and what it cost.
struct TripRow: View {
    let trip: Trip

    @Environment(\.currency) private var currency

    var body: some View {
        HStack(spacing: 12) {
            RowIcon(systemName: "location")
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: trip.title)
                    .font(.subheadline.weight(.semibold))
                Text(verbatim: detail)
                    .font(.footnote)
                    .foregroundStyle(Color.inkMuted)
            }
            Spacer(minLength: 8)
            Text(verbatim: Money.format(trip.spent, currency: currency))
                .font(.subheadline.weight(.semibold))
                .figure()
                .layoutPriority(1)
        }
        .lineLimit(1)
        .foregroundStyle(Color.ink)
        .accessibilityElement(children: .combine)
    }

    /// The route when it has a name of its own, then when, then how far.
    private var detail: String {
        var parts: [String] = []
        if trip.name?.nonEmpty != nil, !trip.route.isEmpty { parts.append(trip.route) }
        parts.append(trip.when)
        if let distance = trip.distance, let unit = trip.vehicle?.distanceUnit { parts.append(unit.format(distance)) }
        return parts.joined(separator: " · ")
    }
}
