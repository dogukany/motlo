//
//  UpcomingRow.swift
//  motlo
//
//  A policy's end or a reminder in the Garage: its tile, its name, who it is
//  with or at what reading, the day, and on the right how long is left, orange
//  once it is close and red once it has passed.
//

import SwiftUI

struct UpcomingRow: View {
    let item: UpcomingItem
    let odometer: Int?

    var body: some View {
        HStack(spacing: 12) {
            RowIcon(systemName: item.systemImage)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: item.title).font(.subheadline.weight(.semibold))
                if !detail.isEmpty {
                    Text(verbatim: detail).font(.footnote).foregroundStyle(Color.inkMuted)
                }
            }
            Spacer(minLength: 8)
            if let remaining = item.remaining(odometer: odometer) {
                Text(verbatim: remaining.text)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(remaining.status.style)
                    .figure()
                    .layoutPriority(1)
            }
        }
        .lineLimit(1)
        .foregroundStyle(Color.ink)
        .accessibilityElement(children: .combine)
    }

    private var detail: String {
        switch item {
        case let .policy(policy):
            [policy.insurer, policy.endDate.short].compactMap { $0 }.joined(separator: " · ")
        case let .reminder(reminder):
            [reminder.dueDate?.short, reminder.dueOdometer.map(Distance.format)]
                .compactMap { $0 }
                .joined(separator: " · ")
        }
    }
}
