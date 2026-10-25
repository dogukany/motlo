//
//  EmptyRow.swift
//  motlo
//
//  A Garage card with nothing in it yet: what would be there and, when
//  something can be added, the blue way to add it.
//

import SwiftUI

struct EmptyRow: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    var action: LocalizedStringKey?
    var perform: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.ink)
            Text(detail)
                .font(.footnote)
                .foregroundStyle(Color.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
            if let action {
                Button(action, action: perform)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.brand)
                    .padding(.top, 4)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
