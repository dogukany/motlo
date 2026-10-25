//
//  AttentionRow.swift
//  motlo
//
//  Something coming up on the Garage: the row, coloured once it is close,
//  and then its one action: a reminder is completed, a document renewed
//  (only a document with an end comes up, so every one can be).
//

import SwiftUI

struct AttentionRow: View {
    let item: UpcomingItem
    /// Due or close: coloured, with its action.
    let isUrgent: Bool
    let act: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            link.buttonStyle(.plain)

            if isUrgent {
                Button(action: act) {
                    actionTitle
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.canvas, in: .capsule)
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.brand)
                .padding(.trailing, 16)
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var actionTitle: Text {
        switch item {
        case .reminder: Text("Complete")
        case .document: Text("Renew")
        }
    }

    /// Opens the document or the reminder; the Garage maps the item to its detail.
    private var link: some View {
        NavigationLink(value: item) {
            UpcomingRow(item: item, colorsStatus: isUrgent)
                .padding(.leading, 16)
                .padding(.vertical, 11)
                .contentShape(.rect)
        }
    }
}
