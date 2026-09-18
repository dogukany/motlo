//
//  NextUpCard.swift
//  motlo
//
//  The next thing coming up: what it is, how far away it is, how much of its
//  period has passed, and what to do about it.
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
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.subject.title)
                        .font(.headline)
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Text(item.value(in: unit))
                    .font(.title3.weight(.bold))
                    .fontDesign(.rounded)
                    .monospacedDigit()
                    .foregroundStyle(item.statusColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .contentTransition(.numericText())
                    .animation(.snappy, value: item.value(in: unit))
            }
            if let elapsed = item.elapsed(now: .now) {
                Capsule()
                    .fill(Color(.quaternarySystemFill))
                    .frame(height: 3)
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
        .floatingCard()
    }

    private var subtitle: String {
        [item.detail(in: unit), item.effectiveDate?.dayAndMonth].compactMap { $0 }.joined(separator: " · ")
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
