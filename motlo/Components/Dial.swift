//
//  Dial.swift
//  motlo
//
//  A gauge in the Garage's blue header: what it measures, where it stands, and
//  the line under it that says since when or compared to what.
//

import SwiftUI

struct Dial: View {
    let symbol: String
    let title: String
    let value: String
    var caption: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 5) {
                Image(systemName: symbol).font(.caption2.weight(.semibold))
                Text(verbatim: title)
                    .font(.caption2.weight(.semibold))
                    .textCase(.uppercase)
                    .kerning(0.4)
            }
            .foregroundStyle(.white.opacity(0.8))
            Text(verbatim: value)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
                .figure()
                .minimumScaleFactor(0.6)
            Text(verbatim: caption ?? " ")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.7))
        }
        .lineLimit(1)
        .padding(.horizontal, 13)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.16), in: .rect(cornerRadius: 16, style: .continuous))
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}
