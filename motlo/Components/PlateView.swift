//
//  PlateView.swift
//  motlo
//
//  The vehicle's plate, drawn as the plate it is: white, black lettering, the
//  proportions of a European plate. No country band — plates differ from
//  country to country and motlo only shows what the owner typed. The width
//  follows from the height, so every plate comes out the same size.
//

import SwiftUI

struct PlateView: View {
    let text: String
    var height: CGFloat = 36
    /// The black edge; off where the plate already stands out from its ground.
    var outlined = true

    /// Close to real plate lettering; ships with iOS.
    static let fontName = "DINAlternate-Bold"
    /// 520 × 110 mm.
    static let aspectRatio = 520.0 / 110

    private var corner: CGFloat { height * 0.16 }

    var body: some View {
        Text(verbatim: text)
            .font(.custom(Self.fontName, fixedSize: height * 0.58))
            .foregroundStyle(Color.plateInk)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.horizontal, height * 0.14)
            .frame(width: height * Self.aspectRatio, height: height)
            .background(.white)
            .clipShape(.rect(cornerRadius: corner))
            .overlay {
                if outlined {
                    RoundedRectangle(cornerRadius: corner)
                        .strokeBorder(Color.plateInk.opacity(0.85), lineWidth: max(1, height * 0.03))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Plate \(text)"))
    }
}

// A plate is a physical object: its colours don't follow the theme.
private extension Color {
    static let plateInk = Color(red: 0.11, green: 0.11, blue: 0.12)
}
