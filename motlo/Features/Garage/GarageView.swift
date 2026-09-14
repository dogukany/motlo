//
//  GarageView.swift
//  motlo
//
//  Garaj sekmesi — GAR-01. Şema v1 gelene kadar örnek veriyle.
//

import SwiftUI

struct GarageView: View {
    private let vehicles: [VehicleSummary] = [.example, .example2]

    private var allHighlights: [GarageHighlight] {
        vehicles.flatMap { vehicle in vehicle.rows.map { GarageHighlight(vehicle: vehicle, row: $0) } }
    }

    /// Gecikmiş/kritik olanlar — üstte tam genişlik banner olarak.
    private var criticalHighlights: [GarageHighlight] {
        allHighlights.filter { $0.row.status == .crit }
    }

    /// Kalanların en acilden başlayarak ilk üçü — ilerleme çubuklu liste.
    private var upcomingHighlights: [GarageHighlight] {
        allHighlights
            .filter { $0.row.status != .crit }
            .sorted { $0.row.status.urgency < $1.row.status.urgency }
            .prefix(3)
            .map { $0 }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(criticalHighlights) { highlight in
                    NavigationLink(value: highlight.vehicle) {
                        UrgentBanner(highlight: highlight)
                    }
                    .buttonStyle(.plain)
                }

                VStack(alignment: .leading, spacing: 28) {
                    if !upcomingHighlights.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            SectionLabel("Yaklaşanlar")
                            GroupedCard {
                                ForEach(Array(upcomingHighlights.enumerated()), id: \.element.id) { index, highlight in
                                    NavigationLink(value: highlight.vehicle) {
                                        ProgressHighlightRow(highlight: highlight)
                                    }
                                    .buttonStyle(.plain)
                                    if index < upcomingHighlights.count - 1 {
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

/// Gecikmiş/kritik bir durum için tam genişlik, kenarlıksız uyarı şeridi —
/// CARFAX ve Benim Aracım gibi rakiplerin de kullandığı, kartlaştırmayan yaklaşım.
private struct UrgentBanner: View {
    let highlight: GarageHighlight

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.subheadline)
            VStack(alignment: .leading, spacing: 1) {
                Text(highlight.row.title)
                    .font(.subheadline.weight(.bold))
                Text("\(highlight.vehicle.plate) · \(highlight.row.detail)")
                    .font(.caption)
                    .opacity(0.85)
            }
            Spacer()
            Text(highlight.row.badgeText)
                .font(.footnote.weight(.heavy))
            Image(systemName: "chevron.right")
                .font(.caption2.weight(.bold))
                .opacity(0.7)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .frame(maxWidth: .infinity)
        .background(MotloColor.crit)
    }
}

/// "Yaklaşanlar" satırı — rozet yerine, ne kadarının tükendiğini gösteren ince bir ilerleme çubuğu.
private struct ProgressHighlightRow: View {
    let highlight: GarageHighlight

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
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
            }
            ProgressView(value: highlight.row.progress)
                .tint(highlight.row.status.tint)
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
