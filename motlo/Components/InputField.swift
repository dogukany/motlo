//
//  InputField.swift
//  motlo
//
//  A field the way motlo's forms ask for things: its name above, a large
//  white box on the canvas to type in, outlined in the brand blue while it has
//  the keyboard. And the suggestions that can sit under one.
//

import SwiftUI

struct InputField<Field: View>: View {
    let label: Text
    var isFocused = false
    /// A unit after what is typed, such as "km".
    var suffix: String?
    @ViewBuilder let field: Field

    init(title: LocalizedStringKey, isFocused: Bool = false, suffix: String? = nil,
         @ViewBuilder field: () -> Field) {
        self.init(label: Text(title), isFocused: isFocused, suffix: suffix, field: field)
    }

    init(label: Text, isFocused: Bool = false, suffix: String? = nil, @ViewBuilder field: () -> Field) {
        self.label = label
        self.isFocused = isFocused
        self.suffix = suffix
        self.field = field()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            label
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
                .padding(.leading, 4)
            HStack(spacing: 8) {
                field.frame(maxWidth: .infinity, alignment: .leading)
                if let suffix {
                    Text(verbatim: suffix).foregroundStyle(.secondary)
                }
            }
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

/// Names to take instead of typing the rest, in one row that scrolls. Ignoring
/// them keeps what was typed.
struct SuggestionChips: View {
    let options: [String]
    let pick: (String) -> Void

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(options, id: \.self) { option in
                    Button { pick(option) } label: {
                        EntryChip(title: Text(verbatim: option))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
        }
        .scrollIndicators(.hidden)
        // Edge to edge, past the form's margins.
        .padding(.horizontal, -16)
        .transition(.opacity)
    }
}
