//
//  GarageView.swift
//  motlo
//
//  Garaj sekmesi — GAR-01. Şema v1 gelene kadar örnek veriyle.
//

import SwiftUI

struct GarageView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                VehicleCard.example
            }
            .padding(16)
        }
        .background(MotloColor.paper)
        .navigationTitle("Garaj")
    }
}

struct VehicleCard: View {
    let plate: String
    let odometerText: String
    let name: String
    let rows: [(title: String, detail: String, badgeText: String, status: MotloStatus)]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                PlateView(plate: plate)
                Spacer()
                Text(odometerText)
                    .font(.system(.footnote, design: .monospaced).weight(.semibold))
                    .foregroundStyle(MotloColor.ink)
            }
            Text(name)
                .font(.subheadline)
                .foregroundStyle(MotloColor.ink2)

            VStack(spacing: 0) {
                ForEach(rows, id: \.title) { row in
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.title)
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(MotloColor.ink)
                            Text(row.detail)
                                .font(.caption2)
                                .foregroundStyle(MotloColor.ink3)
                        }
                        Spacer()
                        StatusBadge(text: row.badgeText, status: row.status)
                    }
                    .padding(.vertical, 8)
                    Divider().overlay(MotloColor.line)
                }
            }
        }
        .padding(14)
        .background(MotloColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(MotloColor.line)
        )
    }

    static let example = VehicleCard(
        plate: "34 MTL 026",
        odometerText: "48.250 km",
        name: "Fiat Egea Cross · 2022",
        rows: [
            ("Trafik sigortası", "07.10.2026", "23 gün", .warn),
            ("Yağ bakımı", "tahmini 28 Ekim", "~2.400 km", .warn),
            ("Muayene", "Mayıs 2027", "8 ay", .ok),
        ]
    )
}

#Preview {
    NavigationStack {
        GarageView()
    }
}
