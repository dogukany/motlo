//
//  DueRow.swift
//  motlo
//
//  One upcoming obligation or service: what it is, when, and how far away.
//

import MotloData
import MotloDomain
import SwiftUI

struct DueRow: View {
    let item: DueItem
    let unit: DistanceUnit

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: item.status == .overdue ? "exclamationmark" : item.subject.systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(item.statusColor)
                .frame(width: 36, height: 36)
                .background(item.statusColor.opacity(0.13), in: .rect(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(item.subject.title)
                    .font(.body.weight(.semibold))
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            Spacer(minLength: 8)
            Text(item.value(in: unit))
                .font(.subheadline.weight(.semibold))
                .fontDesign(.rounded)
                .monospacedDigit()
                .foregroundStyle(item.status == .ok ? .secondary : item.statusColor)
                .contentTransition(.numericText())
                .animation(.snappy, value: item.value(in: unit))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    /// When it falls due.
    private var subtitle: String {
        let date = item.effectiveDate?.dayAndMonth
        return [item.detail(in: unit), date].compactMap { $0 }.joined(separator: " · ")
    }
}
