//
//  VehicleRow.swift
//  motlo
//
//  Garaj listesindeki kompakt araç satırı — en acil durum tek rozette.
//

import SwiftUI

struct VehicleRow: View {
    let vehicle: VehicleSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                PlateView(plate: vehicle.plate)
                Spacer()
                if let worst = vehicle.worstRow {
                    StatusBadge(text: worst.badgeText, status: worst.status)
                }
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(MotloColor.ink3)
            }

            HStack(spacing: 6) {
                Text(vehicle.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(MotloColor.ink)
                    .lineLimit(1)
                Text("·")
                    .foregroundStyle(MotloColor.ink3)
                Text(vehicle.odometerText)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(MotloColor.ink3)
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
}

#Preview {
    VStack(spacing: 10) {
        VehicleRow(vehicle: .example)
        VehicleRow(vehicle: .example2)
    }
    .padding(16)
    .background(MotloColor.paper)
}
