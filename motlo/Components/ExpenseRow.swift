//
//  ExpenseRow.swift
//  motlo
//
//  An expense in a list of them, the same on every screen: the category's
//  tile, what it was (the note when there is one, then the document it pays for,
//  otherwise the category),
//  when and at what reading, and the amount on the right edge every amount and
//  total in the list shares. No chevron: the whole row opens it.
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
                title.font(.subheadline.weight(.semibold))
                if !detail.isEmpty {
                    Text(detail).font(.footnote).foregroundStyle(Color.inkMuted)
                }
            }
            Spacer(minLength: 8)
            Text(Money.format(expense.amountMinor, currency: expense.currencyCode))
                .font(.subheadline.weight(.semibold))
                .figure()
                // The amount is never the part that gets cut short.
                .layoutPriority(1)
        }
        .lineLimit(1)
        // Ink, not the tint, even as a button's label: a colour, since `.primary`
        // would resolve to the button's tint.
        .foregroundStyle(Color.ink)
        .accessibilityElement(children: .combine)
    }

    /// The note, or the document, says more than the category the tile already shows.
    private var title: Text {
        if let notes = expense.notes { return Text(verbatim: notes) }
        if let document = expense.document { return Text(verbatim: document.displayTitle) }
        return Text(expense.category.title)
    }

    private var detail: String {
        var parts: [String] = []
        if expense.notes != nil || expense.document != nil { parts.append(String(localized: expense.category.title)) }
        if showsDate { parts.append(expense.date.short) }
        if showsVehicle, let vehicle = expense.vehicle { parts.append(vehicle.displayName) }
        if let reading = expense.odometer, let unit = expense.vehicle?.distanceUnit { parts.append(unit.format(reading)) }
        return parts.joined(separator: " · ")
    }
}
