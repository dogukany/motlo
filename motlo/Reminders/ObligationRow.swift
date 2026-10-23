//
//  ObligationRow.swift
//  motlo
//
//  An obligation in the Garage's reminders: its kind's tile, its name, who it
//  is with and the day it ends, and on the right how long is left, orange once
//  it is close and red once it has passed.
//

import SwiftUI

struct ObligationRow: View {
    let obligation: Obligation

    var body: some View {
        HStack(spacing: 12) {
            RowIcon(systemName: obligation.kind.systemImage)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: obligation.name)
                if !detail.isEmpty {
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            if let end = obligation.endDate, let days = obligation.daysLeft {
                Text(verbatim: Due.remainingText(daysLeft: days, until: end))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Due.status(daysLeft: days).style)
                    .figure()
                    .layoutPriority(1)
            }
        }
        .lineLimit(1)
        .foregroundStyle(Color.primary)
        .accessibilityElement(children: .combine)
    }

    private var detail: String {
        [obligation.provider, obligation.endDate?.short].compactMap { $0 }.joined(separator: " · ")
    }
}
