//
//  StatusBadge.swift
//  motlo
//
//  Durum rozeti — §8: "Renk tek başına anlam taşımaz, her durumda metin de vardır."
//

import SwiftUI

struct StatusBadge: View {
    let text: String
    let status: MotloStatus

    var body: some View {
        Label {
            Text(text)
        } icon: {
            Circle()
                .fill(status.tint)
                .frame(width: 6, height: 6)
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(status.tint)
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(status.softFill, in: Capsule())
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 12) {
        StatusBadge(text: "8 ay", status: .ok)
        StatusBadge(text: "23 gün", status: .warn)
        StatusBadge(text: "3 gün geçti", status: .crit)
    }
    .padding(40)
    .background(MotloColor.paper)
}
