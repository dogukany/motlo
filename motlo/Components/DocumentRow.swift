//
//  DocumentRow.swift
//  motlo
//
//  A document in a list: what it is, its number, and on the right edge until
//  when, coloured once that is close or past.
//

import SwiftUI

struct DocumentRow: View {
    let document: Document

    var body: some View {
        HStack(spacing: 12) {
            RowIcon(systemName: document.kind.systemImage)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: document.displayTitle)
                    .font(.subheadline.weight(.semibold))
                if let number = document.number?.nonEmpty {
                    Text(verbatim: number)
                        .font(.footnote)
                        .foregroundStyle(Color.inkMuted)
                }
            }
            .lineLimit(1)
            Spacer(minLength: 8)
            if let end = document.validUntil {
                Text(verbatim: end.short)
                    .font(.footnote)
                    .foregroundStyle(Due.status(daysLeft: Due.daysLeft(until: end, now: .now)).style)
                    .figure()
                    .lineLimit(1)
            }
        }
        .foregroundStyle(Color.ink)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
