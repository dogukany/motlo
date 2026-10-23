//
//  Theme.swift
//  motlo
//
//  The few shared looks. Everything else is a standard control: lists, sheets
//  and menus carry iOS's own appearance, in both light and dark.
//

import SwiftUI

/// A row's leading symbol in a grey tile: an anchor for the eye down a list,
/// without colour, since it only says what kind of thing a row is.
struct RowIcon: View {
    let systemName: String

    @ScaledMetric(relativeTo: .body) private var size = 34.0

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.45, weight: .semibold))
            .foregroundStyle(.primary.opacity(0.75))
            .frame(width: size, height: size)
            .background(Color(.tertiarySystemFill), in: .rect(cornerRadius: size * 0.27, style: .continuous))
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
            Text(title).layoutPriority(1)
            field
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
            if let suffix {
                Text(suffix).foregroundStyle(.secondary)
            }
        }
    }
}
