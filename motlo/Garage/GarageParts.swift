//
//  GarageParts.swift
//  motlo
//
//  The pieces the Garage is drawn from: the buttons in its blue bar and the
//  measurement that hands the vehicle's name over to the bar.
//

import SwiftUI

/// True once the hero's name has scrolled under the bar.
struct NameHiddenKey: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

/// The bar's one round button: solid white with the brand blue, for the main action.
struct BarButton: View {
    let systemImage: String
    let label: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Color.brand)
                .frame(width: 36, height: 36)
                .background(.white, in: .circle)
        }
        .accessibilityLabel(Text(label))
    }
}
