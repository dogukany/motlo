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
    var systemImage: String?
    /// After the title, such as the chevron of a menu.
    var trailingImage: String?
    var style = Style.plain
    /// Nothing entered yet: the title is a prompt.
    var isPrompt = false

    enum Style {
        case plain
        /// The chosen one: inverted.
        case selected
    }

    var body: some View {
        HStack(spacing: 5) {
            if let systemImage {
                Image(systemName: systemImage).font(.system(size: 13, weight: .semibold))
            }
            title.lineLimit(1)
            if let trailingImage {
                Image(systemName: trailingImage).font(.caption2.weight(.bold)).foregroundStyle(.secondary)
            }
        }
        .font(.subheadline.weight(.medium))
        .foregroundStyle(foreground)
        .padding(.horizontal, 13)
        .frame(height: 34)
        .background(style == .selected ? Color.primary : Color.surface, in: .capsule)
        .contentShape(.capsule)
    }

    private var foreground: AnyShapeStyle {
        if style == .selected { return AnyShapeStyle(Color(.systemBackground)) }
        return isPrompt ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary)
    }
}
