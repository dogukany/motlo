//
//  ExpenseRow.swift
//  motlo
//
//  An expense in the Garage's recent list: what for, when, and how much. Plain,
//  so a long list stays calm and the amounts are what stand out.
//

import MotloData
import MotloDomain
import SwiftUI

struct ExpenseRow: View {
    let expense: Expense

    var body: some View {
        HStack(spacing: 12) {
            RowIcon(systemName: expense.category.systemImage)
            VStack(alignment: .leading, spacing: 2) {
                Text(expense.category.title)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Text(Money.format(expense.amountMinor, currency: expense.vehicle?.currencyCode ?? ""))
                .font(.subheadline.weight(.medium))
                .figure()
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    private var detail: String {
        var parts = [expense.date.short]
        if let reading = expense.odometer { parts.append(Distance.format(reading)) }
        if let notes = expense.notes { parts.append(notes) }
        return parts.joined(separator: " · ")
    }
}
