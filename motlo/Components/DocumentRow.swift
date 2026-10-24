//
//  DocumentRow.swift
//  motlo
//
//  A document in a list: what it is, its number, and until when.
//

import SwiftUI

/// A document: what it is, its number, and until when.
struct DocumentRow: View {
    let document: Document

    var body: some View {
        HStack(spacing: 12) {
            RowIcon(systemName: document.systemImage)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: document.displayTitle)
                    .font(.subheadline.weight(.semibold))
                let detail = [document.number, document.validUntil.map { String(localized: "Until \($0.short)") }]
                    .compactMap { $0 }
                    .joined(separator: " · ")
                if !detail.isEmpty {
                    Text(verbatim: detail)
                        .font(.footnote)
                        .foregroundStyle(Color.inkMuted)
                }
            }
            .lineLimit(1)
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color.ink)
        .padding(.vertical, 2)
        .contentShape(.rect)
    }
}
