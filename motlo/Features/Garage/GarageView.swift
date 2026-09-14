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
            VStack(alignment: .leading, spacing: 28) {
                if let hero = highlights.first {
                    NavigationLink(value: hero.vehicle) {
                        GarageHeroCard(highlight: hero)
                    }
                    .buttonStyle(.plain)

                    let rest = Array(highlights.dropFirst())
                    if !rest.isEmpty {
                        GroupedCard {
                            ForEach(Array(rest.enumerated()), id: \.element.id) { index, highlight in
                                NavigationLink(value: highlight.vehicle) {
                                    CompactHighlightRow(highlight: highlight)
                                }
                                .buttonStyle(.plain)
                                if index < rest.count - 1 {
                                    Divider().overlay(MotloColor.line).padding(.leading, 16)
                                }
                            }
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 12) {
                    SectionLabel("Araçlar")
                    GroupedCard {
                        ForEach(vehicles) { vehicle in
                            NavigationLink(value: vehicle) {
                                VehicleRow(vehicle: vehicle)
                            }
                            .buttonStyle(.plain)
                            Divider().overlay(MotloColor.line).padding(.leading, 16)
                        }
                        AddVehicleRow()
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

/// Satırları düz, kenarlıksız bir yüzeyde toplayan taşıyıcı — 2012'nin kartlı,
/// 2018'in her satırı ayrı kutu yapan görünümü yerine tek, sakin bir yüzey.
private struct GroupedCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            content
        }
        .background(MotloColor.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 12, y: 4)
    }
}

private struct GarageHighlight: Identifiable {
    let id = UUID()
    let vehicle: VehicleSummary
    let row: VehicleStatusRow
}

/// En acil durum için tek, büyük ve ifadeli bir odak noktası.
private struct GarageHeroCard: View {
    let highlight: GarageHighlight

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(highlight.row.title)
                    .font(.caption.weight(.bold))
                    .tracking(0.3)
                    .textCase(.uppercase)
                    .foregroundStyle(highlight.row.status.tint)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(highlight.row.status.tint.opacity(0.6))
            }

            Text(highlight.row.badgeText)
                .font(.system(size: 34, weight: .heavy, design: .rounded))
                .foregroundStyle(highlight.row.status.tint)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            HStack(spacing: 8) {
                PlateView(plate: highlight.vehicle.plate)
                Text(highlight.vehicle.name)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(MotloColor.ink2)
                    .lineLimit(1)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(highlight.row.status.softFill, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

/// Hero'nun altında kalan ikincil öne çıkanlar — rozet yerine renkli metin, daha sakin.
private struct CompactHighlightRow: View {
    let highlight: GarageHighlight

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(highlight.row.status.tint)
                .frame(width: 7, height: 7)
            VStack(alignment: .leading, spacing: 2) {
                Text(highlight.row.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(MotloColor.ink)
                Text("\(highlight.vehicle.plate) · \(highlight.row.detail)")
                    .font(.caption)
                    .foregroundStyle(MotloColor.ink3)
            }
            Spacer()
            Text(highlight.row.badgeText)
                .font(.system(.footnote, design: .rounded).weight(.semibold))
                .foregroundStyle(highlight.row.status.tint)
            Image(systemName: "chevron.right")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(MotloColor.ink3)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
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
        .background(MotloColor.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 12, y: 4)
    }
}

/// Listenin son satırı — ayrı bir kesikli kutu yerine aynı yüzeyde bir eylem satırı.
private struct AddVehicleRow: View {
    var body: some View {
        Button {
            // Faz 1'de bağlanacak (GAR-01).
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "plus.circle.fill")
                    .font(.title3)
                Text("Araç ekle")
                    .font(.subheadline.weight(.semibold))
                Spacer()
            }
            .foregroundStyle(MotloColor.accent)
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    NavigationStack {
        GarageView()
    }
}
