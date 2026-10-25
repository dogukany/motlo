//
//  CardSection.swift
//  motlo
//
//  A card on the canvas with its label inside it, small and muted, and on the
//  label's line the way to everything behind it. Then its rows (`Rows`).
//

import SwiftUI

struct CardSection<Content: View, Trailing: View>: View {
    let title: Text
    @ViewBuilder let trailing: Trailing
    @ViewBuilder let content: Content

    init(title: Text, @ViewBuilder trailing: () -> Trailing,
         @ViewBuilder content: () -> Content) {
        self.title = title
        self.trailing = trailing()
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                title
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.inkMuted)
                Spacer(minLength: 8)
                // Plain, so the link reads as text on the label's baseline, in
                // the label's size: a system button sets its own metrics.
                trailing
                    .buttonStyle(.plain)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.brand)
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 4)
            content
        }
        .padding(.bottom, 4)
        .background(Color.surface, in: .rect(cornerRadius: 16, style: .continuous))
        .padding(.horizontal, 16)
    }
}

extension CardSection {
    init(title: LocalizedStringKey, @ViewBuilder trailing: () -> Trailing,
         @ViewBuilder content: () -> Content) {
        self.init(title: Text(title), trailing: trailing, content: content)
    }
}

extension CardSection where Trailing == EmptyView {
    init(title: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.init(title: Text(title), trailing: { EmptyView() }, content: content)
    }
}
