//
//  DatedExpenseRow.swift
//  motlo
//
//  An expense in the full list: its day in a column, what it was for and the
//  details under it, the amount on the right and a paperclip when there is a receipt.
//

import SwiftUI

struct DatedExpenseRow: View {
    let expense: Expense
    let showsVehicle: Bool

    var body: some View {
        HStack(spacing: 12) {
            VStack(spacing: 0) {
                Text(expense.date, format: .dateTime.month(.abbreviated))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(expense.date, format: .dateTime.day(.twoDigits))
                    .font(.title3.weight(.semibold))
                    .figure()
            }
            .frame(width: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(expense.category.title)
                if !detail.isEmpty {
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            HStack(spacing: 4) {
                Text(Money.format(expense.amountMinor, currency: expense.vehicle?.currencyCode ?? ""))
                    .font(.subheadline.weight(.semibold))
                    .figure()
                if expense.receipt != nil {
                    Image(systemName: "paperclip")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(Text("Has receipt"))
                }
            }
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    private var detail: String {
        var parts: [String] = []
        if showsVehicle, let name = expense.vehicle?.displayName { parts.append(name) }
        if let reading = expense.odometer { parts.append(Distance.format(reading)) }
        if let notes = expense.notes { parts.append(notes) }
        return parts.joined(separator: " · ")
    }
}
