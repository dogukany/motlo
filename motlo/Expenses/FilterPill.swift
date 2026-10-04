//
//  FilterPill.swift
//  motlo
//
//  A filter's label under the Expenses title: grey when it shows everything,
//  ink when it narrows the list.
//

import SwiftUI

struct FilterPill: View {
    let title: String
    let isActive: Bool

    var body: some View {
        HStack(spacing: 5) {
            Text(verbatim: title)
            Image(systemName: "chevron.down").font(.caption2.weight(.bold))
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(isActive ? Color(.systemBackground) : .primary)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(isActive ? Color.primary : Color(.tertiarySystemFill), in: .capsule)
    }
}
