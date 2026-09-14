//
//  VehicleRow.swift
//  motlo
//
//  Garaj listesindeki kompakt araç satırı — en acil durum tek renkte.
//  Kendi kenarlığı/gölgesi yok; ortak bir yüzeyin (GroupedCard) içine oturur.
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
                    HStack(spacing: 5) {
                        Circle()
                            .fill(worst.status.tint)
                            .frame(width: 6, height: 6)
                        Text(worst.badgeText)
                            .font(.system(.footnote, design: .rounded).weight(.semibold))
                            .foregroundStyle(worst.status.tint)
                    }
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
        .padding(.vertical, 14)
        .padding(.horizontal, 16)
    }
}

#Preview {
    VStack(spacing: 0) {
        VehicleRow(vehicle: .example)
        Divider().padding(.leading, 16)
        VehicleRow(vehicle: .example2)
    }
    .background(MotloColor.surface)
    .padding(16)
    .background(MotloColor.paper)
}
