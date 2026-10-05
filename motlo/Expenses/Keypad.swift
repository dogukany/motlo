//
//  Keypad.swift
//  motlo
//
//  The number pad an expense is typed on. It lives on the screen rather than in
//  the system keyboard, so nothing slides over the rest of the form and there is
//  no keyboard to dismiss. Holding delete clears the whole number.
//

import SwiftUI

struct Keypad: View {
    @Binding var entry: KeypadEntry

    private let rows: [[KeypadEntry.Key?]] = [
        [.digit(1), .digit(2), .digit(3)],
        [.digit(4), .digit(5), .digit(6)],
        [.digit(7), .digit(8), .digit(9)],
        [.separator, .digit(0), .delete],
    ]

    var body: some View {
        Grid(horizontalSpacing: 6, verticalSpacing: 4) {
            ForEach(rows.indices, id: \.self) { row in
                GridRow {
                    ForEach(rows[row].indices, id: \.self) { column in
                        if let key = rows[row][column] { button(for: key) }
                    }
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
            .buttonStyle(KeyStyle())
        case .separator:
            Button { entry.press(key) } label: {
                Text(verbatim: Locale.current.decimalSeparator ?? ".")
            }
            .buttonStyle(KeyStyle())
            .opacity(entry.fractionDigits > 0 ? 1 : 0)
            .disabled(entry.fractionDigits == 0)
            .accessibilityLabel(Text("Decimal separator"))
        case .delete:
            Button { entry.press(key) } label: {
                Image(systemName: "delete.backward")
                    .font(.system(size: 22, weight: .regular))
            }
            .buttonStyle(KeyStyle())
            .simultaneousGesture(LongPressGesture(minimumDuration: 0.5).onEnded { _ in entry.clear() })
            .accessibilityLabel(Text("Delete"))
        }
    }
}

/// A key: the figure alone, with a soft fill only while it is pressed.
private struct KeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 28, weight: .regular, design: .rounded))
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(configuration.isPressed ? Color(.tertiarySystemFill) : .clear,
                        in: .rect(cornerRadius: 16, style: .continuous))
            .contentShape(.rect)
    }
}

/// A small capsule in the editor: a category to pick, or a detail to open.
struct EntryChip: View {
    let title: Text
    var systemImage: String?
    var style = Style.plain

    enum Style {
        /// Not chosen: a soft fill.
        case plain
        /// The chosen category: inverted.
        case selected
        /// A detail: outlined, quieter than the categories.
        case outlined
        /// The detail the keypad is typing into: outlined in the brand blue.
        case focused
    }

    var body: some View {
        HStack(spacing: 5) {
            if let systemImage {
                Image(systemName: systemImage).font(.system(size: 13, weight: .semibold))
            }
            title.lineLimit(1)
            if style == .focused { Caret(height: 16) }
        }
        .font(.subheadline.weight(.medium))
        .foregroundStyle(style == .selected ? Color(.systemBackground) : .primary)
        .padding(.horizontal, 13)
        .frame(height: 36)
        .background(background, in: .capsule)
        .overlay {
            if style == .outlined || style == .focused {
                Capsule().strokeBorder(style == .focused ? Color.brand : Color(.separator),
                                       lineWidth: style == .focused ? 1.5 : 1)
            }
        }
        .contentShape(.capsule)
    }

    private var background: Color {
        switch style {
        case .plain: Color(.tertiarySystemFill)
        case .selected: .primary
        case .outlined, .focused: .clear
        }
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
