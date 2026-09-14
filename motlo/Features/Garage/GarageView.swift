//
//  GarageView.swift
//  motlo
//
//  Garaj sekmesi — GAR-01. Şema v1 gelene kadar örnek veriyle.
//

import SwiftUI

struct GarageView: View {
    private let vehicles: [VehicleSummary] = [.example, .example2]

    /// Tüm araçlardaki durum satırlarının en acilden başlayarak ilk üçü.
    private var highlights: [GarageHighlight] {
        vehicles
            .flatMap { vehicle in vehicle.rows.map { GarageHighlight(vehicle: vehicle, row: $0) } }
            .sorted { $0.row.status.urgency < $1.row.status.urgency }
            .prefix(3)
            .map { $0 }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 10) {
                    SectionLabel("Öne çıkanlar")
                    VStack(spacing: 8) {
                        ForEach(highlights) { highlight in
                            NavigationLink(value: highlight.vehicle) {
                                HighlightRow(highlight: highlight)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    SectionLabel("Araçlar")
                    VStack(spacing: 8) {
                        ForEach(vehicles) { vehicle in
                            NavigationLink(value: vehicle) {
                                VehicleRow(vehicle: vehicle)
                            }
                            .buttonStyle(.plain)
                        }
                        AddVehicleCard()
                    }
                }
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

private struct SectionLabel: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(MotloColor.ink3)
            .textCase(.uppercase)
            .tracking(0.4)
            .padding(.horizontal, 2)
    }
}

private struct GarageHighlight: Identifiable {
    let id = UUID()
    let vehicle: VehicleSummary
    let row: VehicleStatusRow
}

private struct HighlightRow: View {
    let highlight: GarageHighlight

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(highlight.row.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(MotloColor.ink)
                Text("\(highlight.vehicle.plate) · \(highlight.row.detail)")
                    .font(.caption)
                    .foregroundStyle(MotloColor.ink3)
            }
            Spacer()
            StatusBadge(text: highlight.row.badgeText, status: highlight.row.status)
            Image(systemName: "chevron.right")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(MotloColor.ink3)
        }
        .padding(12)
        .background(MotloColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(MotloColor.line)
        )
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
