//
//  FormParts.swift
//  motlo
//
//  Pieces the policy and reminder forms share: a choice as one row of chips, a
//  day in a field, and a switch with a line under it.
//

import SwiftUI

/// One of a few options as a row of chips, edge to edge; the chosen one inverted.
struct ChoiceChips<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let title: (Option) -> LocalizedStringResource
    let systemImage: (Option) -> String

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(options, id: \.self) { option in
                    Button { selection = option } label: {
                        EntryChip(title: Text(title(option)), systemImage: systemImage(option),
                                  style: selection == option ? .selected : .plain)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selection == option ? .isSelected : [])
                }
            }
            .padding(.horizontal, 16)
        }
        .scrollIndicators(.hidden)
        // Edge to edge, past the form's margins.
        .padding(.horizontal, -16)
    }
}

/// A day, picked in the field's box.
struct DateInput: View {
    let label: LocalizedStringKey
    @Binding var date: Date

    var body: some View {
        DatePicker(selection: $date, displayedComponents: .date) { Text(label) }
            .labelsHidden()
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(minHeight: 50)
    }
}

/// A switch on its own card, with what it does under its name.
struct ToggleCard: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .tint(Color.brand)
        .padding(.horizontal, 14)
        .frame(minHeight: 60)
        .background(Color.surface, in: .rect(cornerRadius: 14, style: .continuous))
    }
}
