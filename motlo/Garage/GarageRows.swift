//
//  GarageRows.swift
//  motlo
//
//  The Garage's own rows. Something coming up: how long is left, coloured
//  once it is close, and then its one action. A current insurance policy: who
//  it is with and until when, and how much of its period has run. A reading
//  entered on its own: the day and the reading.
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

            if isUrgent && hasAction {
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

    /// A reminder is marked done; a document is renewed when it comes period
    /// after period. A registration is only opened.
    private var hasAction: Bool {
        switch item {
        case .reminder: true
        case let .document(document): document.isRenewable
        }
    }

    private var actionTitle: Text {
        switch item {
        case .reminder: Text("Mark Done")
        case .document: Text("Renew")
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
        case let .document(document):
            document.validUntil?.short ?? ""
        case let .reminder(reminder):
            [reminder.dueDate?.short, reminder.dueOdometer.map { reminder.vehicle?.distanceUnit.format($0) ?? "" }]
                .compactMap { $0 }
                .joined(separator: " · ")
        }
    }

    /// Opens the document or the reminder; the Garage maps the item to its detail.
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

/// A document that runs for a period, such as an insurance policy: its name,
/// how long is left, how much of the period has run, and who issued it until when.
struct PeriodRow: View {
    let document: Document

    var body: some View {
        let remaining = UpcomingItem.document(document).remaining(odometer: nil)
        HStack(alignment: .top, spacing: 12) {
            RowIcon(systemName: document.systemImage)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(verbatim: document.displayTitle).font(.subheadline.weight(.semibold))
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
        guard let start = document.validFrom, let end = document.validUntil else { return 0 }
        let total = end.timeIntervalSince(start)
        guard total > 0 else { return 1 }
        return min(1, max(0, Date.now.timeIntervalSince(start) / total))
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
        let until = document.validUntil.map {
            String(localized: "Until \($0.formatted(date: .abbreviated, time: .omitted))")
        }
        return [document.issuer, until].compactMap { $0 }.joined(separator: " · ")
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
    let reading: OdometerEntry

    var body: some View {
        HStack(spacing: 12) {
            RowIcon(systemName: "gauge.with.dots.needle.33percent")
            VStack(alignment: .leading, spacing: 2) {
                Text("Odometer").font(.subheadline.weight(.semibold))
                Text(verbatim: reading.date.short).font(.footnote).foregroundStyle(Color.inkMuted)
            }
            Spacer(minLength: 8)
            Text(verbatim: reading.vehicle?.distanceUnit.format(reading.value) ?? "")
                .foregroundStyle(Color.inkMuted)
                .figure()
                .layoutPriority(1)
        }
        .lineLimit(1)
        .foregroundStyle(Color.ink)
        .accessibilityElement(children: .combine)
    }
}
