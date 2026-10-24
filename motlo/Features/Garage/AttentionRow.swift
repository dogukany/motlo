//
//  AttentionRow.swift
//  motlo
//
//  Something coming up on the Garage: the row, coloured once it is close,
//  and then its one action: a reminder is completed, a document renewed.
//

import SwiftUI

struct AttentionRow: View {
    let item: UpcomingItem
    let odometer: Int?
    /// Due or close: coloured, with its action.
    let isUrgent: Bool
    let act: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            link.buttonStyle(.plain)

            if isUrgent && hasAction {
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

    /// A reminder is completed; a document is renewed when it comes period
    /// after period. Any other document is only opened.
    private var hasAction: Bool {
        switch item {
        case .reminder: true
        case let .document(document): document.canRenew
        }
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
            UpcomingRow(item: item, odometer: odometer, colorsStatus: isUrgent)
                .padding(.leading, 16)
                .padding(.vertical, 11)
                .contentShape(.rect)
        }
    }
}
