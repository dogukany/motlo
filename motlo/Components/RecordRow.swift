//
//  RecordRow.swift
//  motlo
//
//  A record in a list of them, the same on every screen: the kind's tile,
//  what it was (the note when there is one, then the document it belongs to,
//  otherwise the kind), when, at what reading and how much fuel, and on the right edge what
//  it cost, when that is known. A bare reading shows the reading there
//  instead. No chevron: the whole row opens it.
//

import SwiftUI

struct RecordRow: View {
    let record: VehicleRecord
    /// Which car it was for, when the list mixes several.
    var showsVehicle = false

    @Environment(\.currency) private var currency

    var body: some View {
        HStack(spacing: 12) {
            RowIcon(systemName: record.kind.systemImage)
            VStack(alignment: .leading, spacing: 2) {
                title.font(.subheadline.weight(.semibold))
                if !detail.isEmpty {
                    Text(detail).font(.footnote).foregroundStyle(Color.inkMuted)
                }
            }
            Spacer(minLength: 8)
            if let trailing {
                trailing
                    .figure()
                    // The amount is never the part that gets cut short.
                    .layoutPriority(1)
            }
        }
        .lineLimit(1)
        // Ink, not the tint, even as a button's label: a colour, since `.primary`
        // would resolve to the button's tint.
        .foregroundStyle(Color.ink)
        .accessibilityElement(children: .combine)
    }

    /// The note, or the document, says more than the kind the tile already shows.
    private var title: Text {
        if let notes = record.notes { return Text(verbatim: notes) }
        if let document = record.document { return Text(verbatim: document.displayTitle) }
        return Text(record.kind.title)
    }

    private var unit: DistanceUnit? { record.vehicle?.distanceUnit }

    private var detail: String {
        var parts: [String] = []
        if record.notes != nil || record.document != nil { parts.append(String(localized: record.kind.title)) }
        parts.append(record.date.short)
        if showsVehicle, let vehicle = record.vehicle { parts.append(vehicle.displayName) }
        if record.kind != .odometer, let reading = record.odometer, let unit { parts.append(unit.format(reading)) }
        if let quantity = record.quantity, let quantityUnit = record.quantityUnit {
            parts.append(quantityUnit.format(quantity))
        }
        return parts.joined(separator: " · ")
    }

    /// What it cost; for a bare reading, the reading, muted.
    private var trailing: Text? {
        if let amount = record.amount {
            return Text(Money.format(amount, currency: currency)).font(.subheadline.weight(.semibold))
        }
        if record.kind == .odometer, let reading = record.odometer, let unit {
            return Text(verbatim: unit.format(reading)).foregroundStyle(Color.inkMuted)
        }
        return nil
    }
}
