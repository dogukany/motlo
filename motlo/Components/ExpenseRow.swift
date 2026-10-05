//
//  ExpenseRow.swift
//  motlo
//
//  An expense in a list of them: what for, when, and how much. Plain,
//  so a long list stays calm and the amounts are what stand out.
//

import SwiftUI

struct ExpenseRow: View {
    let expense: Expense
    /// Off where the list is already grouped by day.
    var showsDate = true
    /// Which car it was for, when the list mixes several.
    var showsVehicle = false

    var body: some View {
        HStack(spacing: 12) {
            RowIcon(systemName: expense.category.systemImage)
            VStack(alignment: .leading, spacing: 2) {
                Text(expense.category.title)
                if !detail.isEmpty {
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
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
        var parts: [String] = []
        if showsDate { parts.append(expense.date.short) }
        if showsVehicle, let vehicle = expense.vehicle { parts.append(vehicle.displayName) }
        if let reading = expense.odometer { parts.append(Distance.format(reading)) }
        if let notes = expense.notes { parts.append(notes) }
        return parts.joined(separator: " · ")
    }
}
