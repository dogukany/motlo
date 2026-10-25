//
//  Chip.swift
//  motlo
//
//  A capsule to pick from a row of them: a category to filter by, a year, a
//  name to take. White on the canvas like the cards; the chosen one inverted.
//

import SwiftUI

struct Chip: View {
    let title: Text
    /// The chosen one: inverted.
    var isSelected = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            title
                .lineLimit(1)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(isSelected ? Color(.systemBackground) : .primary)
                .padding(.horizontal, 13)
                .frame(height: 34)
                .background(isSelected ? Color.primary : Color.surface, in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
