//
//  GarageParts.swift
//  motlo
//
//  The pieces the Garage is drawn from: a grouped card of rows the way a list
//  would draw one, the header's dials and chips, and the measurement that hands
//  the vehicle's name over to the bar.
//

import MotloDomain
import SwiftUI

struct NameHiddenKey: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

/// A titled group of rows, the way a grouped list draws one.
struct CardSection<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.horizontal, 20)

            VStack(spacing: 0) { content }
                .background(Color.surface, in: .rect(cornerRadius: 16, style: .continuous))
                .padding(.horizontal, 16)
        }
    }
}

/// Rows with a hairline between them, like a list's.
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
                Divider().padding(.leading, 16)
            }
            row(element)
        }
    }
}

struct EmptyRow: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    let action: LocalizedStringKey
    let perform: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.medium))
            Text(detail)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button(action, action: perform)
                .font(.subheadline.weight(.medium))
                .padding(.top, 4)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct MoreLabel: View {
    let title: LocalizedStringKey

    var body: some View {
        HStack {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.tint)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(.rect)
    }
}

/// The Garage's one action, floating clear of the content in the corner the
/// thumb already rests in. Solid brand blue so it reads as motlo's own button
/// against both the canvas and the cards it passes over.
struct AddButtonLabel: View {
    var body: some View {
        Image(systemName: "plus")
            .font(.system(size: 22, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 56, height: 56)
            .background(Color.brand, in: .circle)
            .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
    }
}

/// One of the hero's two dials: what it measures, where it stands, and the
/// line under it that says since when.
struct Dial: View {
    let symbol: String
    let title: LocalizedStringKey
    let value: String
    let caption: String

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.caption2.weight(.semibold))
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .textCase(.uppercase)
                    .kerning(0.4)
            }
            .foregroundStyle(.white.opacity(0.8))
            Text(value)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
                .monospacedDigit()
                .contentTransition(.numericText())
                .minimumScaleFactor(0.6)
            Text(caption)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.7))
        }
        .lineLimit(1)
        .padding(.horizontal, 13)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.16), in: .rect(cornerRadius: 16, style: .continuous))
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// A small fact about the car, such as what it runs on.
struct Chip: View {
    let symbol: String
    let title: LocalizedStringResource

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .semibold))
            Text(title)
                .font(.caption.weight(.medium))
        }
        .foregroundStyle(.white.opacity(0.9))
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(.white.opacity(0.16), in: .capsule)
    }
}
