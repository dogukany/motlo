//
//  Models.swift
//  MotloData
//
//  SwiftData modelleri. CloudKit senkronizasyonu sonradan açılabilsin diye
//  kurallara baştan uyuyor: her alanın varsayılanı var ya da opsiyonel,
//  ilişkiler opsiyonel ve ters yönlü, benzersizlik kısıtı yok. Enum'lar ham
//  string olarak saklanır; tipli erişim aşağıdaki extension'larda.
//

import Foundation
import MotloDomain
import SwiftData

@Model
public final class Vehicle {
    public var id: UUID = UUID()
    public var plate: String = ""
    public var nickname: String?
    public var make: String = ""
    public var model: String?
    public var modelYear: Int?
    public var fuelRaw: String?
    public var firstRegistration: Date?
    public var countryCode: String = "TR"
    public var distanceUnitRaw: String = DistanceUnit.kilometers.rawValue
    public var currencyCode: String = "TRY"
    public var createdAt: Date = Date.now

    @Relationship(deleteRule: .cascade, inverse: \VehicleRecord.vehicle)
    public var records: [VehicleRecord]? = []
    @Relationship(deleteRule: .cascade, inverse: \OdometerReading.vehicle)
    public var odometerReadings: [OdometerReading]? = []
    @Relationship(deleteRule: .cascade, inverse: \VehicleDocument.vehicle)
    public var documents: [VehicleDocument]? = []

    public init(plate: String, make: String, countryCode: String) {
        let rules = Countries.rules(for: countryCode)
        self.plate = plate
        self.make = make
        self.countryCode = rules.countryCode
        self.distanceUnitRaw = rules.distanceUnit.rawValue
        self.currencyCode = rules.currencyCode
    }
}

@Model
public final class VehicleRecord {
    public var id: UUID = UUID()
    public var kindRaw: String = RecordKind.other.rawValue
    public var coverageRaw: String?
    public var expenseCategoryRaw: String?
    /// Bakım kalemleri (MaintenanceItem ham değerleri).
    public var itemsRaw: [String] = []
    public var title: String?
    /// İşlemin yapıldığı ya da poliçenin başladığı gün.
    public var date: Date = Date.now
    public var expiryDate: Date?
    public var nextDueDate: Date?
    public var mileage: Int?
    public var nextDueMileage: Int?
    /// Tutar, para biriminin en küçük biriminde (kuruş, cent).
    public var amountMinor: Int?
    public var currencyCode: String?
    public var providerName: String?
    public var notes: String?
    public var createdAt: Date = Date.now

    public var vehicle: Vehicle?
    /// Kayda eklenen fatura ve poliçeler kayıtla birlikte silinir.
    @Relationship(deleteRule: .cascade, inverse: \VehicleDocument.record)
    public var documents: [VehicleDocument]? = []

    public init(kind: RecordKind, date: Date = .now) {
        self.kindRaw = kind.rawValue
        self.date = date
    }
}

@Model
public final class OdometerReading {
    public var id: UUID = UUID()
    public var date: Date = Date.now
    public var value: Int = 0
    public var vehicle: Vehicle?

    public init(value: Int, date: Date = .now) {
        self.value = value
        self.date = date
    }
}

/// Belgeler sekmesi araçtan listeler; bir kayda eklenen dosyada `vehicle` de dolu olur.
@Model
public final class VehicleDocument {
    public var id: UUID = UUID()
    public var kindRaw: String = DocumentKind.other.rawValue
    public var fileName: String?
    public var createdAt: Date = Date.now
    @Attribute(.externalStorage) public var data: Data?

    public var vehicle: Vehicle?
    public var record: VehicleRecord?

    public init(kind: DocumentKind, data: Data?, fileName: String? = nil) {
        self.kindRaw = kind.rawValue
        self.data = data
        self.fileName = fileName
    }
}

// MARK: - Tipli erişim

extension Vehicle {
    public var fuel: FuelType? {
        get { fuelRaw.flatMap(FuelType.init) }
        set { fuelRaw = newValue?.rawValue }
    }

    public var distanceUnit: DistanceUnit { DistanceUnit(rawValue: distanceUnitRaw) ?? .kilometers }
    public var rules: any CountryRules { Countries.rules(for: countryCode) }

    /// Takma ad yoksa "Marka Model".
    public var displayName: String {
        nickname ?? [make, model].compactMap { $0 }.joined(separator: " ")
    }

    public func dueItems(now: Date = .now, calendar: Calendar = .current) -> [DueItem] {
        DueCalculator(rules: rules, calendar: calendar).dueItems(
            vehicle: VehicleSnapshot(id: id, countryCode: countryCode, firstRegistration: firstRegistration, trackingStart: createdAt),
            records: (records ?? []).map(\.snapshot),
            readings: odometerHistory,
            now: now)
    }

    /// Km girişleri ve km'si yazılı kayıtlar. Servis kaydındaki km ayrıca girilmez,
    /// tahmine kendiliğinden katılır.
    var odometerHistory: [OdometerSnapshot] {
        (odometerReadings ?? []).map(\.snapshot)
            + (records ?? []).compactMap { record in record.mileage.map { OdometerSnapshot(date: record.date, value: $0) } }
    }
}

extension VehicleRecord {
    public var kind: RecordKind {
        get { RecordKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }

    public var coverage: InsuranceCoverage? {
        get { coverageRaw.flatMap(InsuranceCoverage.init) }
        set { coverageRaw = newValue?.rawValue }
    }

    public var expenseCategory: ExpenseCategory? {
        get { expenseCategoryRaw.flatMap(ExpenseCategory.init) }
        set { expenseCategoryRaw = newValue?.rawValue }
    }

    public var items: [MaintenanceItem] {
        get { itemsRaw.compactMap(MaintenanceItem.init) }
        set { itemsRaw = newValue.map(\.rawValue) }
    }

    var snapshot: RecordSnapshot {
        RecordSnapshot(kind: kind, coverage: coverage, date: date, expiryDate: expiryDate, nextDueDate: nextDueDate,
                       mileage: mileage, nextDueMileage: nextDueMileage, items: items)
    }
}

extension OdometerReading {
    var snapshot: OdometerSnapshot { OdometerSnapshot(date: date, value: value) }
}

extension VehicleDocument {
    public var kind: DocumentKind {
        get { DocumentKind(rawValue: kindRaw) ?? .other }
        set { kindRaw = newValue.rawValue }
    }
}
