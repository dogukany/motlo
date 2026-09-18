//
//  CountryRules.swift
//  MotloDomain
//
//  Everything country specific, in one type. Currency and distance unit come
//  from the region, so every country works out of the box with user-entered
//  dates. Countries whose inspection and tax calendars we know are one entry
//  each in `known`.
//

import Foundation

/// Concept names come from the package's own String Catalog.
private let strings = LocalizedStringResource.BundleDescription.atURL(Bundle.module.bundleURL)

public struct InspectionSchedule: Sendable, Equatable {
    /// Months after first registration.
    public var firstAfterMonths: Int
    public var everyMonths: Int

    public init(firstAfterMonths: Int, everyMonths: Int) {
        self.firstAfterMonths = firstAfterMonths
        self.everyMonths = everyMonths
    }
}

public struct CountryRules: Sendable {
    public var countryCode: String
    public var currencyCode: String
    public var distanceUnit: DistanceUnit
    /// Code in the blue band on the left of the plate; no band when nil.
    public var plateBandCode: String?
    /// When nil, inspection dates come only from records.
    public var inspection: InspectionSchedule?
    /// Months whose last day is a tax installment deadline; when empty, tax dates come from records.
    public var taxInstallmentMonths: [Int]
    /// Local names (Kasko, MTV…); anything missing uses the generic name.
    var localNames: [DueSubject: LocalizedStringResource]

    public init(countryCode: String) {
        let code = countryCode.uppercased()
        self = Self.known[code] ?? CountryRules(code: code)
    }

    private init(code: String,
                 plateBandCode: String? = nil,
                 inspection: InspectionSchedule? = nil,
                 taxInstallmentMonths: [Int] = [],
                 localNames: [DueSubject: LocalizedStringResource] = [:]) {
        let region = Locale(identifier: "und_\(code)")
        self.countryCode = code
        self.currencyCode = region.currency?.identifier ?? "EUR"
        self.distanceUnit = region.measurementSystem == .metric ? .kilometers : .miles
        self.plateBandCode = plateBandCode
        self.inspection = inspection
        self.taxInstallmentMonths = taxInstallmentMonths
        self.localNames = localNames
    }
}

// MARK: - Known countries

extension CountryRules {
    /// Only what can't be derived from the region.
    private static let known: [String: CountryRules] = [
        "TR": CountryRules(
            code: "TR",
            plateBandCode: "TR",
            // Private cars: first inspection 3 years after registration, then every 2 years.
            inspection: InspectionSchedule(firstAfterMonths: 36, everyMonths: 24),
            // MTV is paid in two installments, due at the end of January and July.
            taxInstallmentMonths: [1, 7],
            localNames: [
                .obligation(.insurance, .liability):
                    LocalizedStringResource("rules.tr.liability", defaultValue: "Traffic insurance", bundle: strings),
                .obligation(.insurance, .comprehensive):
                    LocalizedStringResource("rules.tr.comprehensive", defaultValue: "Kasko", bundle: strings),
                .obligation(.tax, nil):
                    LocalizedStringResource("rules.tr.tax", defaultValue: "Vehicle tax (MTV)", bundle: strings),
            ]),
    ]
}

// MARK: - Derived

extension CountryRules {
    public func name(for kind: RecordKind, coverage: InsuranceCoverage?) -> LocalizedStringResource {
        localNames[.obligation(kind, kind == .insurance ? coverage : nil)] ?? Self.genericName(for: kind, coverage: coverage)
    }

    /// With no inspection on record, the first scheduled inspection after `date`.
    public func suggestedInspection(firstRegistration: Date, after date: Date, calendar: Calendar) -> Date? {
        guard let inspection,
              var due = calendar.date(byAdding: .month, value: inspection.firstAfterMonths, to: firstRegistration)
        else { return nil }
        while due < date {
            guard let next = calendar.date(byAdding: .month, value: inspection.everyMonths, to: due) else { return nil }
            due = next
        }
        return due
    }

    /// Installment deadlines between `from` and `to`, sorted.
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

    private static func genericName(for kind: RecordKind, coverage: InsuranceCoverage?) -> LocalizedStringResource {
        switch (kind, coverage) {
        case (.inspection, _): LocalizedStringResource("rules.inspection", defaultValue: "Inspection", bundle: strings)
        case (.insurance, .liability?): LocalizedStringResource("rules.liability", defaultValue: "Liability insurance", bundle: strings)
        case (.insurance, .comprehensive?):
            LocalizedStringResource("rules.comprehensive", defaultValue: "Comprehensive insurance", bundle: strings)
        case (.insurance, _): LocalizedStringResource("rules.insurance", defaultValue: "Insurance", bundle: strings)
        case (.tax, _): LocalizedStringResource("rules.tax", defaultValue: "Vehicle tax", bundle: strings)
        case (.maintenance, _): LocalizedStringResource("rules.maintenance", defaultValue: "Maintenance", bundle: strings)
        case (.repair, _): LocalizedStringResource("rules.repair", defaultValue: "Repair", bundle: strings)
        case (.expense, _): LocalizedStringResource("rules.expense", defaultValue: "Expense", bundle: strings)
        case (.other, _): LocalizedStringResource("rules.other", defaultValue: "Other", bundle: strings)
        }
    }
}
