//
//  Theme.swift
//  motlo
//
//  The few shared looks. Everything else is a standard control: lists, sheets
//  and menus carry iOS's own appearance, in both light and dark.
//

import SwiftUI

/// A row's leading symbol, at a consistent size. Tinted when it carries a signal,
/// plain and secondary when it is only telling you what kind of thing a row is.
struct RowIcon: View {
    let systemName: String
    var tint: Color?

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(tint ?? .secondary)
            .frame(width: 29, height: 29)
            .background {
                if let tint {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(tint.opacity(0.14))
                }
            }
            .accessibilityHidden(true)
    }
}

/// A figure that should line up and not jump as it changes.
extension View {
    func figure() -> some View {
        monospacedDigit().contentTransition(.numericText())
    }
}

/// A labelled field in a form: the label on the left, what you type on the
/// right, and its unit or currency after it. Not `LabeledContent`, which is for
/// values you only read — its content does not take taps.
struct FieldRow<Field: View>: View {
    let title: LocalizedStringKey
    var suffix: String?
    @ViewBuilder let field: Field

    var body: some View {
        HStack(spacing: 8) {
            Text(title)
                .layoutPriority(1)
            field
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
            if let suffix {
                Text(suffix)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// A section's label: small, monospaced and as written, not shouted in capitals.
struct MonoLabel: View {
    let title: LocalizedStringKey

    init(_ title: LocalizedStringKey) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(.caption.monospaced())
            .foregroundStyle(.secondary)
            .textCase(nil)
    }
}

/// A date that may not be known yet: "Choose date" until one is picked, then a
/// date picker with a way back to none.
struct OptionalDateRow: View {
    let title: LocalizedStringResource
    @Binding var date: Date?
    /// Where the picker starts when a date is first chosen.
    var suggestion: Date = Calendar.current.date(byAdding: .year, value: 1, to: .now) ?? .now

    var body: some View {
        if let chosen = date {
            HStack(spacing: 8) {
                DatePicker(selection: Binding(get: { chosen }, set: { date = $0 }), displayedComponents: .date) {
                    Text(title)
                }
                Button { date = nil } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("No date"))
            }
        } else {
            Button { date = suggestion } label: {
                HStack {
                    Text(title).foregroundStyle(Color.primary)
                    Spacer()
                    Text("Choose date").foregroundStyle(Color.accentColor)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }
}
