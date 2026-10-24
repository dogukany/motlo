//
//  PeriodRow.swift
//  motlo
//
//  A document that runs for a period, such as an insurance policy: how long
//  is left, how much of the period has run, who issued it and until when.
//

import SwiftUI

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
