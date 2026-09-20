//
//  RecordRow.swift
//  motlo
//
//  One record, wherever it's listed: the Garage's recent activity and the
//  History tab. What it is, when, and what it cost.
//

import MotloData
import MotloDomain
import SwiftUI

struct RecordRow: View {
    let record: VehicleRecord
    let unit: DistanceUnit

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(.tint)
                .frame(width: 40, height: 40)
                .background(Color.accentColor.opacity(0.13), in: .rect(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(record.title)
                    .font(.body.weight(.semibold))
                    .lineLimit(2)
                Text(details)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            if let amount = record.amountMinor, let currency = record.currencyCode {
                Text(Money.format(minor: amount, currency: currency, wholeUnits: true))
                    .font(.figures(18, relativeTo: .body))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private var icon: String {
        record.kind == .expense ? (record.expenseCategory ?? .other).systemImage : record.kind.systemImage
    }

    /// The day, or the period an obligation covers; then where, at what mileage and, without a
    /// catalog behind it, what the owner actually wrote in notes.
    private var details: String {
        var day = record.date.formatted(.dateTime.day().month())
        if [RecordKind.insurance, .inspection, .tax].contains(record.kind), let end = record.nextDueDate {
            day += " – " + end.dayAndMonth
        }
        let notes = [RecordKind.maintenance, .repair, .other].contains(record.kind) ? record.notes : nil
        return [day, record.providerName, record.mileage.map(unit.format), notes]
            .compactMap { $0 }
            .joined(separator: " · ")
    }
}

extension VehicleRecord {
    /// What the record is, in the owner's words: the expense or the policy.
    var title: String {
        switch kind {
        case .insurance: String(localized: (coverage ?? .other).title)
        case .expense: String(localized: (expenseCategory ?? .other).title)
        default: String(localized: kind.title)
        }
    }
}
