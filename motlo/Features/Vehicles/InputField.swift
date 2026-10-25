//
//  InputField.swift
//  motlo
//
//  A field the way the vehicle form asks for things: its name above, a large
//  white box on the canvas to type in, outlined in the brand blue while it has
//  the keyboard.
//

import SwiftUI

struct InputField<Field: View>: View {
    let label: Text
    var isFocused = false
    @ViewBuilder let field: Field

    init(title: LocalizedStringKey, isFocused: Bool = false, @ViewBuilder field: () -> Field) {
        self.label = Text(title)
        self.isFocused = isFocused
        self.field = field()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            label
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
                .padding(.leading, 4)
            field
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .frame(minHeight: 50)
                .background(Color.surface, in: .rect(cornerRadius: 14, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.brand, lineWidth: 1.5)
                        .opacity(isFocused ? 1 : 0)
                }
                .animation(.snappy(duration: 0.15), value: isFocused)
        }
    }
}
