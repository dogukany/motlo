//
//  DueItem+Display.swift
//  motlo
//
//  How a due item reads, in the app and in the widgets: its date badge, what it
//  is, how far away it is and the colour of its status.
//

import MotloDomain
import SwiftUI

struct DateBadge: View {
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

    /// Rings, bars and icons: red when overdue, amber when soon, blue otherwise.
    var statusColor: Color {
        switch status {
        case .overdue: .statusOverdue
        case .soon: .statusSoon
        case .ok: .accentColor
        }
    }

    var tint: Color {
        switch status {
        case .overdue: .statusOverdue
        case .soon: .statusSoon
        case .ok: .secondary
        }
    }
}

extension DueSubject {
    var systemImage: String {
        switch self {
        case let .obligation(kind, _): kind.systemImage
        case .maintenance: RecordKind.maintenance.systemImage
        }
    }
}
