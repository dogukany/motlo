//
//  GarageRows.swift
//  motlo
//
//  The Garage's own rows. Something coming up: how long is left, coloured
//  once it is close, and then its one action. A current policy: who it is with and until when. A reading typed on
//  its own: the day and the reading.
//

import SwiftData
import SwiftUI

struct AttentionRow: View {
    let item: UpcomingItem
    let odometer: Int?
    /// Due or close: coloured, with its action.
    let isUrgent: Bool
    let act: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            link.buttonStyle(.plain)

            if isUrgent {
                Button(action: act) {
                    actionTitle
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.canvas, in: .capsule)
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.brand)
                .padding(.trailing, 16)
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var actionTitle: Text {
        switch item {
        case .reminder: Text("Mark Done")
        case .policy: Text("Renew")
        }
    }

    /// "18 days · 10 Nov": how long is left, coloured by how close, then when.
    private var subtitle: Text {
        let due = dueSummary
        guard let remaining = item.remaining(odometer: odometer) else {
            return Text(verbatim: due).foregroundStyle(Color.inkMuted)
        }
        let left = Text(verbatim: remaining.text).foregroundStyle(isUrgent ? remaining.status.style : AnyShapeStyle(Color.inkMuted))
        return due.isEmpty ? left : left + Text(verbatim: " · \(due)").foregroundStyle(Color.inkMuted)
    }

    private var dueSummary: String {
        switch item {
        case let .policy(policy):
            policy.endDate.short
        case let .reminder(reminder):
            [reminder.dueDate?.short, reminder.dueOdometer.map(Distance.format)]
                .compactMap { $0 }
                .joined(separator: " · ")
        }
    }

    /// Opens the policy or the reminder; the Garage maps the item to its detail.
    private var link: some View {
        NavigationLink(value: item) { label }
    }

    private var label: some View {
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
        .padding(.leading, 16)
        .padding(.vertical, 11)
        .contentShape(.rect)
    }
}

struct PolicyRow: View {
    let policy: Policy

    var body: some View {
        let remaining = UpcomingItem.policy(policy).remaining(odometer: nil)
        HStack(alignment: .top, spacing: 12) {
            RowIcon(systemName: policy.coverage.systemImage)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(verbatim: policy.title).font(.subheadline.weight(.semibold))
                    Spacer(minLength: 8)
                    if let remaining {
                        Text(verbatim: remaining.text)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(remaining.status.style)
                            .figure()
                    }
                }
                PeriodBar(fraction: elapsed, tint: barTint(remaining?.status))
                Text(verbatim: detail).font(.footnote).foregroundStyle(Color.inkMuted)
            }
        }
        .lineLimit(1)
        .foregroundStyle(Color.ink)
        .accessibilityElement(children: .combine)
    }

    /// How much of the period has gone.
    private var elapsed: Double {
        let total = policy.endDate.timeIntervalSince(policy.startDate)
        guard total > 0 else { return 1 }
        return min(1, max(0, Date.now.timeIntervalSince(policy.startDate) / total))
    }

    private func barTint(_ status: Due.Status?) -> Color {
        switch status {
        case .overdue: .overdue
        case .soon: .attention
        default: .brand
        }
    }

    /// "Allianz · Until 12 Mar 2027".
    private var detail: String {
        let until = String(localized: "Until \(policy.endDate.formatted(date: .abbreviated, time: .omitted))")
        return [policy.insurer, until].compactMap { $0 }.joined(separator: " · ")
    }
}

/// A thin track and how far along it is: a period that has run, not a gauge to read.
struct PeriodBar: View {
    let fraction: Double
    let tint: Color

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(tint.opacity(0.15))
                Capsule().fill(tint).frame(width: max(5, proxy.size.width * fraction))
            }
        }
        .frame(height: 5)
        .accessibilityHidden(true)
    }
}

struct ReadingRow: View {
    let reading: OdometerReading

    var body: some View {
        HStack(spacing: 12) {
            RowIcon(systemName: "gauge.with.dots.needle.33percent")
            VStack(alignment: .leading, spacing: 2) {
                Text("Odometer").font(.subheadline.weight(.semibold))
                Text(verbatim: reading.date.short).font(.footnote).foregroundStyle(Color.inkMuted)
            }
            Spacer(minLength: 8)
            Text(verbatim: Distance.format(reading.value))
                .foregroundStyle(Color.inkMuted)
                .figure()
                .layoutPriority(1)
        }
        .lineLimit(1)
        .foregroundStyle(Color.ink)
        .accessibilityElement(children: .combine)
    }
}
