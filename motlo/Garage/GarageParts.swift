//
//  GarageParts.swift
//  motlo
//
//  The pieces the Garage is drawn from: the measurement that hands the
//  vehicle's name over to the bar, the way to all expenses, and the add button.
//

import SwiftUI

/// True once the hero's name has scrolled under the bar.
struct NameHiddenKey: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

/// The way from a card to the whole list behind it.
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
