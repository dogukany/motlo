//
//  MascotBadge.swift
//  motlo
//
//  The smiling car on the icon's blue. Only in empty states; the paywall shows
//  the car on its own gradient.
//

import SwiftUI

struct MascotBadge: View {
    var size: CGFloat = 112

    var body: some View {
        Image("Mascot")
            .resizable()
            .scaledToFit()
            .padding(size * 0.12)
            .frame(width: size, height: size)
            .background(LinearGradient.brand, in: .rect(cornerRadius: size * 0.28, style: .continuous))
            .accessibilityHidden(true)
    }
}
