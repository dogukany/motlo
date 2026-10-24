//
//  Chip.swift
//  motlo
//
//  A capsule to pick from a row of them: a category to filter by, a name to
//  take. White on the canvas like the cards; the chosen one inverted.
//

import SwiftUI

struct EntryChip: View {
    let title: Text
    /// The chosen one: inverted.
    var isSelected = false

    var body: some View {
        title
            .lineLimit(1)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(isSelected ? Color(.systemBackground) : .primary)
            .padding(.horizontal, 13)
            .frame(height: 34)
            .background(isSelected ? Color.primary : Color.surface, in: .capsule)
            .contentShape(.capsule)
    }
}
