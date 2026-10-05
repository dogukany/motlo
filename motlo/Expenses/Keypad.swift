//
//  Keypad.swift
//  motlo
//
//  The number pad an expense is typed on. It lives on the screen rather than in
//  the system keyboard, so nothing slides over the rest of the form and there is
//  no keyboard to dismiss. Its digits are white keys on the canvas; holding
//  delete clears the whole number.
//

import SwiftUI

struct Keypad: View {
    @Binding var entry: KeypadEntry

    private let rows: [[KeypadEntry.Key]] = [
        [.digit(1), .digit(2), .digit(3)],
        [.digit(4), .digit(5), .digit(6)],
        [.digit(7), .digit(8), .digit(9)],
        [.separator, .digit(0), .delete],
    ]

    var body: some View {
        VStack(spacing: 8) {
            ForEach(rows.indices, id: \.self) { row in
                HStack(spacing: 8) {
                    ForEach(rows[row], id: \.self) { button(for: $0) }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: entry)
    }

    @ViewBuilder
    private func button(for key: KeypadEntry.Key) -> some View {
        switch key {
        case let .digit(digit):
            Button { entry.press(key) } label: {
                Text(verbatim: digit.formatted())
            }
            .buttonStyle(KeyStyle(isKey: true))
        case .separator:
            Button { entry.press(key) } label: {
                Text(verbatim: Locale.current.decimalSeparator ?? ".")
            }
            .buttonStyle(KeyStyle(isKey: false))
            .opacity(entry.fractionDigits > 0 ? 1 : 0)
            .disabled(entry.fractionDigits == 0)
            .accessibilityLabel(Text("Decimal separator"))
        case .delete:
            Button { entry.press(key) } label: {
                Image(systemName: "delete.backward").font(.system(size: 21, weight: .medium))
            }
            .buttonStyle(KeyStyle(isKey: false))
            .simultaneousGesture(LongPressGesture(minimumDuration: 0.5).onEnded { _ in entry.clear() })
            .accessibilityLabel(Text("Delete"))
        }
    }
}

/// A digit is a white key on the canvas; the separator and delete are bare,
/// so the digits read as the pad.
private struct KeyStyle: ButtonStyle {
    let isKey: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 26, weight: .medium))
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity, minHeight: 46, maxHeight: 58)
            .background(isKey ? Color.surface : .clear, in: .rect(cornerRadius: 14, style: .continuous))
            .overlay {
                if configuration.isPressed {
                    RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.primary.opacity(0.08))
                }
            }
            .contentShape(.rect)
    }
}

/// A capsule in the editor: a category to pick or a detail to open, white on
/// the canvas like the ledger's cards.
struct EntryChip: View {
    let title: Text
    var systemImage: String?
    /// After the title, such as the chevron of a menu.
    var trailingImage: String?
    var style = Style.plain
    /// Nothing entered yet: the title is a prompt.
    var isPrompt = false

    enum Style {
        case plain
        /// The chosen category: inverted.
        case selected
        /// The detail the keypad is typing into: outlined in the brand blue.
        case focused
    }

    var body: some View {
        HStack(spacing: 5) {
            if let systemImage {
                Image(systemName: systemImage).font(.system(size: 13, weight: .semibold))
            }
            title.lineLimit(1)
            if let trailingImage {
                Image(systemName: trailingImage).font(.caption2.weight(.bold)).foregroundStyle(.secondary)
            }
            if style == .focused { Caret(height: 16) }
        }
        .font(.subheadline.weight(.medium))
        .foregroundStyle(foreground)
        .padding(.horizontal, 13)
        .frame(height: 36)
        .background(style == .selected ? Color.primary : Color.surface, in: .capsule)
        .overlay {
            if style == .focused { Capsule().strokeBorder(Color.brand, lineWidth: 1.5) }
        }
        .contentShape(.capsule)
    }

    private var foreground: AnyShapeStyle {
        if style == .selected { return AnyShapeStyle(Color(.systemBackground)) }
        return isPrompt ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary)
    }
}

/// The blinking bar where the next digit goes.
struct Caret: View {
    var height: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visible = true

    var body: some View {
        Capsule()
            .fill(Color.brand)
            .frame(width: max(2, height * 0.05), height: height)
            .opacity(visible ? 1 : 0)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.5).repeatForever()) { visible = false }
            }
            .accessibilityHidden(true)
    }
}
