//
//  Cards.swift
//  motlo
//
//  A card on the canvas with its label inside it, small and muted, and on the
//  label's line the way to everything behind it. Then its rows, with a hairline
//  between them.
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

/// Rows with a hairline between them, starting where the text does.
struct Rows<Element: Identifiable, Row: View>: View {
    let elements: [Element]
    @ViewBuilder let row: (Element) -> Row

    init(_ elements: [Element], @ViewBuilder row: @escaping (Element) -> Row) {
        self.elements = elements
        self.row = row
    }

    var body: some View {
        ForEach(Array(elements.enumerated()), id: \.element.id) { index, element in
            if index > 0 {
                Rectangle().fill(Color.hairline).frame(height: 0.5).padding(.leading, 64)
            }
            row(element)
        }
    }
}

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
