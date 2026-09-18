//
//  DueRow.swift
//  motlo
//
//  One upcoming obligation or service: its date, what it is and how far away it is.
//

import MotloData
import MotloDomain
import SwiftUI

struct DueRow: View {
    let item: DueItem
    let vehicle: Vehicle

    var body: some View {
        HStack(spacing: 16) {
            DateBadge(date: item.effectiveDate)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.subject.title)
                    .font(.body.weight(.semibold))
                Text(item.detail(in: vehicle.distanceUnit))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Text(item.value(in: vehicle.distanceUnit))
                .font(.subheadline.weight(.semibold))
                .fontDesign(.rounded)
                .monospacedDigit()
                .foregroundStyle(item.tint)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

private struct DateBadge: View {
    let date: Date?

    var body: some View {
        VStack(spacing: 0) {
            if let date {
                Text(date, format: .dateTime.month(.abbreviated))
                    .font(.caption2.weight(.semibold))
                    .textCase(.uppercase)
                    .foregroundStyle(.tertiary)
                Text(date, format: .dateTime.day())
                    .font(.title2.weight(.semibold))
                    .fontDesign(.rounded)
                    .monospacedDigit()
            } else {
                Image(systemName: "gauge.with.dots.needle.33percent")
                    .font(.title3)
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(width: 44)
    }
}

extension DueItem {
    func detail(in unit: DistanceUnit) -> String {
        switch subject {
        case .obligation(.insurance, _): String(localized: "Policy ends")
        case .obligation(.inspection, _): String(localized: "Valid until")
        case .obligation(.tax, _): String(localized: "Next payment")
        case .obligation: ""
        case let .maintenance(item): item.intervalDescription(in: unit)
        }
    }

    /// How far away it is: days or months, the distance left, or how late it is.
    func value(in unit: DistanceUnit) -> String {
        if status == .overdue {
            if let daysLeft, daysLeft < 0 { return String(localized: "\(-daysLeft) days late") }
            if let distanceLeft, distanceLeft < 0 { return String(localized: "\(unit.format(-distanceLeft)) over") }
        }
        if trigger == .distance, let distanceLeft { return "~" + unit.format(distanceLeft) }
        guard let daysLeft else { return "" }
        if daysLeft == 0 { return String(localized: "Today") }
        if daysLeft < 45 { return String(localized: "\(daysLeft) days") }
        return String(localized: "\(Int((Double(daysLeft) / 30.44).rounded())) months")
    }

    var tint: Color {
        switch status {
        case .overdue: .statusOverdue
        case .soon: .statusSoon
        case .ok: .secondary
        }
    }
}
