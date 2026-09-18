//
//  NextUpCard.swift
//  motlo
//
//  The next thing coming up: how far away it is, how much of its period has
//  passed, and what to do about it.
//

import MotloDomain
import SwiftUI

struct NextUpCard: View {
    let item: DueItem
    let unit: DistanceUnit
    /// The record's document, such as the policy, when there is one.
    let documentTitle: String?
    let act: () -> Void
    let openDocument: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Next up")
                    .textCase(.uppercase)
                    .font(.caption.weight(.bold))
                    .kerning(0.4)
                    .foregroundStyle(item.statusColor)
                Spacer()
                if let date = item.effectiveDate {
                    Text(date.dayAndMonth)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            HStack(alignment: .lastTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.subject.title)
                        .font(.title3.weight(.semibold))
                    Text(item.detail(in: unit))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Text(item.value(in: unit))
                    .font(.title.weight(.bold))
                    .fontDesign(.rounded)
                    .monospacedDigit()
                    .foregroundStyle(item.statusColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .contentTransition(.numericText())
                    .animation(.snappy, value: item.value(in: unit))
            }
            .padding(.top, 6)
            if let elapsed = item.elapsed(now: .now) {
                Capsule()
                    .fill(Color(.tertiarySystemFill))
                    .frame(height: 6)
                    .overlay(alignment: .leading) {
                        GeometryReader { proxy in
                            Capsule().fill(item.statusColor).frame(width: proxy.size.width * elapsed)
                        }
                    }
                    .padding(.top, 14)
                    .accessibilityHidden(true)
                    .animation(.easeOut(duration: 0.6), value: elapsed)
            }
            HStack(spacing: 8) {
                PillButton(title: String(localized: item.subject.action), systemImage: "plus", prominent: true, action: act)
                if let documentTitle {
                    PillButton(title: documentTitle, systemImage: "doc.text", action: openDocument)
                }
            }
            .padding(.top, 14)
        }
        .padding(16)
        .card()
    }
}

extension DueSubject {
    /// What the owner does when it comes up.
    var action: LocalizedStringResource {
        switch self {
        case .obligation(.tax, _): "Log payment"
        case .obligation: "Renew"
        case .maintenance: "Log service"
        }
    }
}
