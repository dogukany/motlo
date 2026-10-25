//
//  RowIcon.swift
//  motlo
//
//  The grey tile with a row's symbol, the same down every list.
//

import SwiftUI

/// A row's leading symbol in a grey tile: an anchor for the eye down a list,
/// without colour, since it only says what kind of thing a row is.
struct RowIcon: View {
    let systemName: String

    @ScaledMetric(relativeTo: .body) private var size = 36.0

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.42, weight: .medium))
            .foregroundStyle(Color.ink)
            .frame(width: size, height: size)
            .background(Color.tile, in: .rect(cornerRadius: size * 0.25, style: .continuous))
            .accessibilityHidden(true)
    }
}
