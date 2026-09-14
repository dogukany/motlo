//
//  PlateView.swift
//  motlo
//
//  Türk plakası biçiminde araç kimliği — §8: "Plaka kimliktir."
//

import SwiftUI

struct PlateView: View {
    let plate: String
    var large: Bool = false

    private let band = Color(red: 11 / 255, green: 61 / 255, blue: 145 / 255)
    private let ink = Color(red: 14 / 255, green: 17 / 255, blue: 21 / 255)

    private var cornerRadius: CGFloat { large ? 7 : 5 }
    private var borderWidth: CGFloat { large ? 2 : 1.2 }
    private var bandFontSize: CGFloat { large ? 13 : 9 }
    private var noFontSize: CGFloat { large ? 22 : 13 }
    private var verticalPadding: CGFloat { large ? 7 : 4.5 }

    var body: some View {
        HStack(spacing: 0) {
            Text("TR")
                .font(.system(size: bandFontSize, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, large ? 6 : 4)
                .frame(maxHeight: .infinity)
                .background(band)

            Text(plate)
                .font(.system(size: noFontSize, weight: .bold))
                .tracking(0.5)
                .foregroundStyle(ink)
                .padding(.horizontal, large ? 10 : 7)
                .padding(.vertical, verticalPadding)
        }
        .fixedSize()
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(ink, lineWidth: borderWidth)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Plaka \(plate)")
    }
}

#Preview {
    VStack(spacing: 20) {
        PlateView(plate: "34 MTL 026", large: true)
        PlateView(plate: "34 MTL 026")
        PlateView(plate: "06 ABC 4521")
    }
    .padding(40)
    .background(MotloColor.paper)
}
