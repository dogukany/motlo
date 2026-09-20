//
//  PlateView.swift
//  motlo
//
//  A vehicle's plate: European-size, with a blue band on the left when the
//  caller passes one (motlo is Turkey-only, so always "TR" for now). Width
//  follows from height, so every plate has the same size.
//

import SwiftUI

struct PlateView: View {
    let text: String
    let bandCode: String?
    let height: CGFloat

    /// Close to real plate lettering; ships with iOS.
    static let fontName = "DINAlternate-Bold"
    /// 520 × 110 mm.
    private static let aspectRatio = 520.0 / 110

    private var corner: CGFloat { height * 0.15 }

    var body: some View {
        HStack(spacing: 0) {
            if let bandCode {
                PlateBand(code: bandCode, height: height)
            }
            Text(verbatim: text)
                .font(.custom(Self.fontName, fixedSize: height * 0.66))
                .foregroundStyle(Color.plateInk)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.horizontal, height * 0.14)
                .frame(maxWidth: .infinity)
        }
        .frame(width: height * Self.aspectRatio, height: height)
        .background(.white)
        .clipShape(.rect(cornerRadius: corner))
        .overlay {
            RoundedRectangle(cornerRadius: corner)
                .strokeBorder(Color.plateInk, lineWidth: max(1, height * 0.04))
        }
        .shadow(color: .black.opacity(0.18), radius: height * 0.1, y: height * 0.06)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Plate \(text)"))
    }
}

private struct PlateBand: View {
    let code: String
    let height: CGFloat

    var body: some View {
        Text(verbatim: code)
            .font(.custom(PlateView.fontName, fixedSize: height * 0.25))
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, height * 0.04)
            .padding(.bottom, height * 0.1)
            // The border covers the band's left edge; centre the code in what's visible.
            .padding(.leading, max(1, height * 0.04))
            .frame(width: height * 0.46)
            .frame(maxHeight: .infinity, alignment: .bottom)
            .background(Color.plateBand)
    }
}

// A plate is a physical object: its colours don't follow the theme.
private extension Color {
    static let plateInk = Color(red: 0.08, green: 0.08, blue: 0.09)
    static let plateBand = Color(red: 0.0, green: 0.2, blue: 0.6)
}

#Preview {
    VStack(spacing: 14) {
        PlateView(text: "34 MTL 026", bandCode: "TR", height: 44)
        PlateView(text: "34 MTL 026", bandCode: "TR", height: 26)
        PlateView(text: "B MW 1234", bandCode: nil, height: 44)
    }
    .padding()
}
