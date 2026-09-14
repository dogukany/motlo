//
//  GarageView.swift
//  motlo
//
//  Garaj sekmesi — GAR-01. Şema v1 gelene kadar örnek veriyle.
//

import SwiftUI

struct GarageView: View {
    private let vehicles: [VehicleSummary] = [.example, .example2]

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                ForEach(vehicles) { vehicle in
                    NavigationLink(value: vehicle) {
                        VehicleRow(vehicle: vehicle)
                    }
                    .buttonStyle(.plain)
                }
                AddVehicleCard()
            }
            .padding(16)
        }
        .background(MotloColor.paper)
        .navigationTitle("Garaj")
        .navigationDestination(for: VehicleSummary.self) { vehicle in
            VehicleDetailView(vehicle: vehicle)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    // Eylemler Faz 1'de bağlanacak (GAR-02, SRV-03, BLG-01).
                    Button("Belge tara", systemImage: "doc.text.viewfinder") {}
                    Button("Servis kaydı", systemImage: "wrench.and.screwdriver") {}
                    Button("Yakıt kaydı", systemImage: "fuelpump") {}
                    Button("Km güncelle", systemImage: "gauge.with.dots.needle.33percent") {}
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                }
            }
        }
    }
}

struct VehicleCard: View {
    let vehicle: VehicleSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                PlateView(plate: vehicle.plate)
                Spacer()
                Text(vehicle.odometerText)
                    .font(.system(.subheadline, design: .monospaced).weight(.semibold))
                    .foregroundStyle(MotloColor.ink)
            }
            Text(vehicle.name)
                .font(.subheadline)
                .foregroundStyle(MotloColor.ink2)

            VStack(spacing: 0) {
                Divider().overlay(MotloColor.line)
                ForEach(vehicle.rows, id: \.title) { row in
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
                    .padding(.vertical, 10)
                    Divider().overlay(MotloColor.line)
                }
            }
        }
        .padding(16)
        .background(MotloColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(MotloColor.line)
        )
    }
}

/// Boş alanı doldurmak yerine bir sonraki adımı gösteren "hayalet" kart.
private struct AddVehicleCard: View {
    var body: some View {
        Button {
            // Faz 1'de bağlanacak (GAR-01).
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "plus.circle")
                    .font(.title3)
                Text("Araç ekle")
                    .font(.subheadline.weight(.semibold))
                Spacer()
            }
            .foregroundStyle(MotloColor.ink2)
            .padding(16)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(MotloColor.lineStrong, style: StrokeStyle(lineWidth: 1.3, dash: [5, 5]))
            )
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    NavigationStack {
        GarageView()
    }
}
