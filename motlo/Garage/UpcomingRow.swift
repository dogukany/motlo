//
//  UpcomingRow.swift
//  motlo
//
//  A document's end or a reminder: its tile, its name, who issued it or at
//  what reading, the day, and on the right how long is left, orange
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
        case let .document(document):
            [document.issuer, document.validUntil?.short].compactMap { $0 }.joined(separator: " · ")
        case let .reminder(reminder):
            [reminder.dueDate?.short, reminder.dueOdometer.map { reminder.vehicle?.distanceUnit.format($0) ?? "" }]
                .compactMap { $0 }
                .joined(separator: " · ")
        }
    }
}
