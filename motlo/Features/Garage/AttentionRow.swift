//
//  AttentionRow.swift
//  motlo
//
//  Something coming up on the Garage: the row, and once it is due or close,
//  coloured, with its one action: a reminder is completed by writing down what
//  was done, a document renewed (only a document with an end comes up, so
//  every one can be).
//

import SwiftUI

struct AttentionRow: View {
    let item: UpcomingItem

    @Environment(AppRouter.self) private var router

    private var isUrgent: Bool { item.status <= .soon }

    var body: some View {
        HStack(spacing: 12) {
            // Opens the document or the reminder.
            NavigationLink(value: item) {
                UpcomingRow(item: item, colorsStatus: isUrgent)
                    .padding(.leading, 16)
                    .padding(.vertical, 11)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)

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

    private func act() {
        switch item {
        case let .reminder(reminder): router.sheet = .completing(reminder)
        case let .document(document): router.sheet = .renewing(document)
        }
    }
}
