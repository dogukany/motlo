//
//  DueRow.swift
//  motlo
//
//  One upcoming obligation or service: its date, what it is and how far away it is.
//

import MotloData
import MotloDomain
import SwiftUI

struct DueRow: View {
    let item: DueItem
    let vehicle: Vehicle

    var body: some View {
        HStack(spacing: 16) {
            DateBadge(date: item.effectiveDate)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.subject.title)
                    .font(.body.weight(.semibold))
                Text(item.detail(in: vehicle.distanceUnit))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Text(item.value(in: vehicle.distanceUnit))
                .font(.subheadline.weight(.semibold))
                .fontDesign(.rounded)
                .monospacedDigit()
                .foregroundStyle(item.tint)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}
