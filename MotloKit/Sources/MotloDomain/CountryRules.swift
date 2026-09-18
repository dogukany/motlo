//
//  CountryRules.swift
//  MotloDomain
//
//  Ülkeye özgü her şey burada: kullanıcıya gösterilen adlar, muayene ve vergi
//  takvimi, varsayılan bakım aralıkları. Kayıt yapısı her ülkede aynı kalır;
//  yeni ülke = yeni bir CountryRules.
//

import Foundation

/// Kavram adları paketin kendi String Catalog'undan gelir.
private let strings = LocalizedStringResource.BundleDescription.atURL(Bundle.module.bundleURL)

public struct MaintenanceInterval: Sendable, Equatable {
    /// Aracın mesafe biriminde.
    public var distance: Int?
    public var months: Int?

    public init(distance: Int?, months: Int?) {
        self.distance = distance
        self.months = months
    }
}

public protocol CountryRules: Sendable {
    var countryCode: String { get }
    var currencyCode: String { get }
    var distanceUnit: DistanceUnit { get }

    /// Kurulumda sorulan, takip edilmesi beklenen yükümlülükler.
    var expectedObligations: [DueSubject] { get }

    func name(for kind: RecordKind, coverage: InsuranceCoverage?) -> LocalizedStringResource

    /// Hiç muayene kaydı yokken ilk tescilden önerilen, `date`'ten sonraki ilk muayene.
    func suggestedInspection(firstRegistration: Date, after date: Date, calendar: Calendar) -> Date?
    /// Son muayeneden sonraki geçerlilik süresi (ay).
    var inspectionValidityMonths: Int? { get }

    /// Vergi taksitlerinin son günlerinin ayları; boşsa vergi kayda dayalıdır.
    var taxInstallmentMonths: [Int] { get }

    func defaultInterval(for item: MaintenanceItem) -> MaintenanceInterval?
}

extension CountryRules {
    /// Taksitlerin son günleri, `from` ile `to` arasında sıralı.
    public func taxDeadlines(from: Date, to: Date, calendar: Calendar) -> [Date] {
        guard !taxInstallmentMonths.isEmpty else { return [] }
        let firstYear = calendar.component(.year, from: from)
        let lastYear = calendar.component(.year, from: to)
        let start = calendar.startOfDay(for: from)
        var deadlines: [Date] = []
        for year in firstYear...lastYear {
            for month in taxInstallmentMonths {
                guard let firstDay = calendar.date(from: DateComponents(year: year, month: month, day: 1)),
                      let days = calendar.range(of: .day, in: .month, for: firstDay),
                      let lastDay = calendar.date(from: DateComponents(year: year, month: month, day: days.count))
                else { continue }
                if lastDay >= start && lastDay <= to { deadlines.append(lastDay) }
            }
        }
        return deadlines.sorted()
    }
}

public enum Countries {
    public static func rules(for code: String) -> any CountryRules {
        switch code.uppercased() {
        case "TR": TurkeyRules()
        default: GenericRules(countryCode: code.uppercased())
        }
    }
}

// MARK: - Türkiye

public struct TurkeyRules: CountryRules {
    public let countryCode = "TR"
    public let currencyCode = "TRY"
    public let distanceUnit = DistanceUnit.kilometers
    public let expectedObligations: [DueSubject] = [
        .obligation(.inspection, nil),
        .obligation(.insurance, .liability),
        .obligation(.tax, nil),
    ]

    public init() {}

    public func name(for kind: RecordKind, coverage: InsuranceCoverage?) -> LocalizedStringResource {
        switch (kind, coverage) {
        case (.insurance, .liability?): LocalizedStringResource("rules.tr.liability", defaultValue: "Traffic insurance", bundle: strings)
        case (.insurance, .comprehensive?): LocalizedStringResource("rules.tr.comprehensive", defaultValue: "Kasko", bundle: strings)
        case (.tax, _): LocalizedStringResource("rules.tr.tax", defaultValue: "Vehicle tax (MTV)", bundle: strings)
        default: GenericRules(countryCode: countryCode).name(for: kind, coverage: coverage)
        }
    }

    // Hususi otomobil: tescilden 3 yıl sonra ilk muayene, sonra 2 yılda bir.
    // Ticari araçlarda süre farklı; kullanıcı tarihi her zaman düzeltebilir.
    public func suggestedInspection(firstRegistration: Date, after date: Date, calendar: Calendar) -> Date? {
        guard var due = calendar.date(byAdding: .year, value: 3, to: firstRegistration) else { return nil }
        while due < date {
            guard let next = calendar.date(byAdding: .year, value: 2, to: due) else { return nil }
            due = next
        }
        return due
    }

    public let inspectionValidityMonths: Int? = 24

    /// MTV iki taksit: ocak ve temmuz sonu.
    public let taxInstallmentMonths = [1, 7]

    public func defaultInterval(for item: MaintenanceItem) -> MaintenanceInterval? {
        switch item {
        case .engineOil, .oilFilter, .cabinFilter: MaintenanceInterval(distance: 15_000, months: 12)
        case .airFilter, .fuelFilter: MaintenanceInterval(distance: 30_000, months: 24)
        case .sparkPlugs: MaintenanceInterval(distance: 60_000, months: 48)
        case .timingBelt: MaintenanceInterval(distance: 90_000, months: 60)
        case .brakePads: MaintenanceInterval(distance: 40_000, months: nil)
        case .brakeFluid, .airConditioning: MaintenanceInterval(distance: nil, months: 24)
        case .coolant, .transmissionFluid: MaintenanceInterval(distance: 60_000, months: 48)
        case .battery: MaintenanceInterval(distance: nil, months: 48)
        case .tyres: MaintenanceInterval(distance: 40_000, months: 60)
        case .tyreRotation: MaintenanceInterval(distance: 10_000, months: 12)
        case .alignment: MaintenanceInterval(distance: 20_000, months: 12)
        }
    }
}

// MARK: - Kuralı tanımlanmamış ülkeler

/// Takvim tamamen kayıtlardan gelir: kullanıcı bitiş ya da sonraki tarihi girer.
public struct GenericRules: CountryRules {
    public let countryCode: String
    public let expectedObligations: [DueSubject] = [.obligation(.insurance, .liability)]
    public let inspectionValidityMonths: Int? = nil
    public let taxInstallmentMonths: [Int] = []

    public init(countryCode: String) {
        self.countryCode = countryCode
    }

    public var currencyCode: String {
        Locale(identifier: "und_\(countryCode)").currency?.identifier ?? "EUR"
    }

    public var distanceUnit: DistanceUnit {
        ["US", "GB", "LR", "MM"].contains(countryCode) ? .miles : .kilometers
    }

    public func name(for kind: RecordKind, coverage: InsuranceCoverage?) -> LocalizedStringResource {
        switch (kind, coverage) {
        case (.inspection, _): LocalizedStringResource("rules.inspection", defaultValue: "Inspection", bundle: strings)
        case (.insurance, .liability?): LocalizedStringResource("rules.liability", defaultValue: "Liability insurance", bundle: strings)
        case (.insurance, .comprehensive?):
            LocalizedStringResource("rules.comprehensive", defaultValue: "Comprehensive insurance", bundle: strings)
        case (.insurance, _): LocalizedStringResource("rules.insurance", defaultValue: "Insurance", bundle: strings)
        case (.tax, _): LocalizedStringResource("rules.tax", defaultValue: "Vehicle tax", bundle: strings)
        case (.registration, _): LocalizedStringResource("rules.registration", defaultValue: "Registration", bundle: strings)
        case (.maintenance, _): LocalizedStringResource("rules.maintenance", defaultValue: "Maintenance", bundle: strings)
        case (.repair, _): LocalizedStringResource("rules.repair", defaultValue: "Repair", bundle: strings)
        case (.expense, _): LocalizedStringResource("rules.expense", defaultValue: "Expense", bundle: strings)
        case (.other, _): LocalizedStringResource("rules.other", defaultValue: "Other", bundle: strings)
        }
    }

    public func suggestedInspection(firstRegistration: Date, after date: Date, calendar: Calendar) -> Date? { nil }

    /// Türkiye'deki aralıklar; mil kullanan ülkelerde 500 mile yuvarlanır.
    public func defaultInterval(for item: MaintenanceItem) -> MaintenanceInterval? {
        guard let km = TurkeyRules().defaultInterval(for: item) else { return nil }
        guard distanceUnit == .miles else { return km }
        let miles = km.distance.map { Int((Double($0) / 1.609344 / 500).rounded()) * 500 }
        return MaintenanceInterval(distance: miles, months: km.months)
    }
}
