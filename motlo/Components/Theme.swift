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

/// A button that dips slightly while held. For real actions, not for rows that
/// only navigate.
struct PressButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressButtonStyle {
    static var press: PressButtonStyle { PressButtonStyle() }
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
