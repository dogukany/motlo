//
//  UpcomingRow.swift
//  motlo
//
//  A document's end or a reminder, the same wherever it is listed: its tile,
//  its name, and under it how long is left and when. How long is left is
//  orange once it is close and red once it has passed, unless the list
//  keeps it quiet.
//

import SwiftUI

struct UpcomingRow: View {
    let item: UpcomingItem
    let odometer: Int?
    /// Off where only what is due should stand out.
    var colorsStatus = true

    var body: some View {
        HStack(spacing: 12) {
            RowIcon(systemName: item.systemImage)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: item.title).font(.subheadline.weight(.semibold))
                subtitle.font(.footnote)
            }
            Spacer(minLength: 0)
        }
        .lineLimit(1)
        .foregroundStyle(Color.ink)
        .accessibilityElement(children: .combine)
    }

    /// "18 days · 10 Nov": how long is left, then when.
    private var subtitle: Text {
        let due = dueSummary
        guard let remaining = item.remaining(odometer: odometer) else {
            return Text(verbatim: due).foregroundStyle(Color.inkMuted)
        }
        let left = Text(verbatim: remaining.text)
            .foregroundStyle(colorsStatus ? remaining.status.style : AnyShapeStyle(Color.inkMuted))
        return due.isEmpty ? left : left + Text(verbatim: " · \(due)").foregroundStyle(Color.inkMuted)
    }

    /// The day, and for a reminder the reading, it is due by.
    private var dueSummary: String {
        switch item {
        case let .document(document):
            document.validUntil?.short ?? ""
        case let .reminder(reminder):
            [reminder.dueDate?.short, reminder.dueOdometer.flatMap { reading in reminder.vehicle?.distanceUnit.format(reading) }]
                .compactMap { $0 }
                .joined(separator: " · ")
        }
    }
}
