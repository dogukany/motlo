//
//  DomainTypes.swift
//  MotloDomain
//
//  Ülkeden bağımsız çekirdek kavramlar. Veritabanında "MTV", "Kasko" gibi
//  yerel isimler yok; kullanıcıya gösterilen ad ülke kurallarından gelir
//  (bkz. CountryRules).
//

import Foundation

/// Bir kaydın ne olduğu. Yükümlülükler (muayene, sigorta, vergi, tescil) ile
/// bakım ve masraf aynı kayıt yapısını kullanır.
public enum RecordKind: String, Codable, CaseIterable, Sendable {
    case inspection      // periyodik muayene: TÜVTÜRK, MOT, HU…
    case insurance       // kapsamı InsuranceCoverage ile
    case tax             // araç vergisi: MTV, Vehicle Tax, Kfz-Steuer…
    case registration    // tescil yenileme (ör. ABD eyaletleri)
    case maintenance     // periyodik bakım kalemleri
    case repair
    case expense         // yakıt, otopark, köprü…
    case other

    /// Son tarihi olan, kaçırılınca yaptırımı olan kayıtlar.
    public var isObligation: Bool {
        switch self {
        case .inspection, .insurance, .tax, .registration: true
        default: false
        }
    }
}

public enum InsuranceCoverage: String, Codable, CaseIterable, Sendable {
    case liability       // zorunlu üçüncü şahıs sorumluluk (TR: trafik sigortası)
    case comprehensive   // isteğe bağlı kapsamlı (TR: kasko)
    case other
}

public enum ProviderKind: String, Codable, CaseIterable, Sendable {
    case authorized, independent, selfService, other
}

public enum ExpenseCategory: String, Codable, CaseIterable, Sendable {
    case fuel, charging, parking, tolls, fine, wash, tyres, accessories, other
}

public enum FuelType: String, Codable, CaseIterable, Sendable {
    case petrol, diesel, lpg, hybrid, electric, other
}

public enum DistanceUnit: String, Codable, CaseIterable, Sendable {
    case kilometers, miles
}

public enum DocumentKind: String, Codable, CaseIterable, Sendable {
    case registration, insurancePolicy, inspectionReport, invoice, salesContract, warranty, driverLicence, other
}

/// Bakım kataloğu. Aralıklar ülke kurallarından gelir ve "varsayılan"dır;
/// üretici kılavuzu esastır.
public enum MaintenanceItem: String, Codable, CaseIterable, Sendable {
    case engineOil, oilFilter, airFilter, cabinFilter, fuelFilter, sparkPlugs, timingBelt
    case brakePads, brakeFluid, coolant, transmissionFluid, battery, tyres, tyreRotation, alignment, airConditioning
}

// MARK: - Hesaplama girdileri (kalıcılıktan bağımsız anlık görüntüler)

public struct VehicleSnapshot: Sendable {
    public var id: UUID
    public var countryCode: String
    public var firstRegistration: Date?
    /// Bu tarihten önceki yükümlülük dönemleri "halledilmiş" sayılır; kullanıcı
    /// aracı eklemeden önceki vergileri kaydetmediği için gecikmiş görünmesin.
    public var trackingStart: Date

    public init(id: UUID, countryCode: String, firstRegistration: Date?, trackingStart: Date) {
        self.id = id
        self.countryCode = countryCode
        self.firstRegistration = firstRegistration
        self.trackingStart = trackingStart
    }
}

public struct RecordSnapshot: Sendable {
    public var kind: RecordKind
    public var coverage: InsuranceCoverage?
    public var date: Date
    public var expiryDate: Date?
    public var nextDueDate: Date?
    public var mileage: Int?
    public var nextDueMileage: Int?
    public var items: [MaintenanceItem]

    public init(kind: RecordKind, coverage: InsuranceCoverage? = nil, date: Date, expiryDate: Date? = nil,
                nextDueDate: Date? = nil, mileage: Int? = nil, nextDueMileage: Int? = nil, items: [MaintenanceItem] = []) {
        self.kind = kind
        self.coverage = coverage
        self.date = date
        self.expiryDate = expiryDate
        self.nextDueDate = nextDueDate
        self.mileage = mileage
        self.nextDueMileage = nextDueMileage
        self.items = items
    }
}

public struct OdometerSnapshot: Sendable {
    public var date: Date
    public var value: Int

    public init(date: Date, value: Int) {
        self.date = date
        self.value = value
    }
}
