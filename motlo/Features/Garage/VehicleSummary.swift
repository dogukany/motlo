//
//  VehicleSummary.swift
//  motlo
//
//  Şema v1 gelene kadar örnek veri modeli.
//

import Foundation

struct VehicleStatusRow: Hashable {
    let title: String
    let detail: String
    let badgeText: String
    let status: MotloStatus
    /// Aralığın ne kadarının tükendiği (0...1) — "Yaklaşanlar"da ilerleme çubuğu için.
    let progress: Double
}

struct VehicleSummary: Identifiable, Hashable {
    let id: String
    let plate: String
    let odometerText: String
    let name: String
    let rows: [VehicleStatusRow]

    /// Liste satırında tek rozet için en acil durum (kırmızı > amber > yeşil).
    var worstRow: VehicleStatusRow? {
        rows.min { $0.status.urgency < $1.status.urgency }
    }

    static let example = VehicleSummary(
        id: "34 MTL 026",
        plate: "34 MTL 026",
        odometerText: "48.250 km",
        name: "Fiat Egea Cross · 2022",
        rows: [
            VehicleStatusRow(title: "Trafik sigortası", detail: "07.10.2026", badgeText: "23 gün", status: .warn, progress: 0.78),
            VehicleStatusRow(title: "Yağ bakımı", detail: "tahmini 28 Ekim", badgeText: "~2.400 km", status: .warn, progress: 0.72),
            VehicleStatusRow(title: "Muayene", detail: "Mayıs 2027", badgeText: "8 ay", status: .ok, progress: 0.25),
        ]
    )

    static let example2 = VehicleSummary(
        id: "06 ABC 4521",
        plate: "06 ABC 4521",
        odometerText: "112.030 km",
        name: "Honda Civic · 2016",
        rows: [
            VehicleStatusRow(title: "Muayene", detail: "hedef 11.09.2026", badgeText: "3 gün geçti", status: .crit, progress: 1),
            VehicleStatusRow(title: "Kasko", detail: "12.03.2027", badgeText: "6 ay", status: .ok, progress: 0.35),
        ]
    )
}
