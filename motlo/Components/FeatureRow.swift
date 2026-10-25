//
//  FeatureRow.swift
//  motlo
//
//  What motlo does, or what Pro adds, as one line: a blue symbol on its tint,
//  a title and what it means. The onboarding and motlo Pro list them alike.
//

import SwiftUI

struct FeatureRow: View {
    let systemImage: String
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    /// The symbol bounces whenever this changes: as the line comes in.
    var bounce = false

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.brand)
                .frame(width: 40, height: 40)
                .background(Color.brand.opacity(0.1), in: .rect(cornerRadius: 12, style: .continuous))
                .symbolEffect(.bounce, value: bounce)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline).foregroundStyle(Color.ink)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(Color.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
