import Foundation
import MotloDomain
import Testing

@Suite("Country rules")
struct CountryRulesTests {
    @Test func turkeyUsesLocalTerms() {
        let rules = CountryRules(countryCode: "tr")
        #expect(rules.countryCode == "TR")
        #expect(rules.currencyCode == "TRY")
        #expect(rules.plateBandCode == "TR")
        #expect(String(localized: rules.name(for: .tax, coverage: nil)) == "Vehicle tax (MTV)")
        #expect(String(localized: rules.name(for: .insurance, coverage: .comprehensive)) == "Kasko")
    }

    @Test func turkishTaxDeadlinesAreEndOfJanuaryAndJuly() {
        let deadlines = CountryRules(countryCode: "TR").taxDeadlines(from: Fixture.date("2026-02-01"), to: Fixture.date("2027-12-31"),
                                                                     calendar: Fixture.calendar)
        #expect(deadlines.compactMap(Fixture.day) == ["2026-07-31", "2027-01-31", "2027-07-31"])
    }

    @Test(arguments: ["GB", "US"])
    func milesCountries(code: String) {
        #expect(CountryRules(countryCode: code).distanceUnit == .miles)
    }

    /// Countries outside `known` work from their region and get no invented calendar.
    @Test(arguments: zip(["DE", "JP", "BR", "ZA"], ["EUR", "JPY", "BRL", "ZAR"]))
    func unlistedCountriesWorkFromRegion(code: String, currency: String) {
        let rules = CountryRules(countryCode: code)
        #expect(rules.currencyCode == currency)
        #expect(rules.distanceUnit == .kilometers)
        #expect(rules.plateBandCode == nil)
        #expect(rules.taxInstallmentMonths.isEmpty)
        #expect(rules.suggestedInspection(firstRegistration: .now, after: .now, calendar: Fixture.calendar) == nil)
        #expect(String(localized: rules.name(for: .insurance, coverage: .comprehensive)) == "Comprehensive insurance")
    }

    @Test func mileIntervalsAreRounded() {
        #expect(MaintenanceItem.engineOil.defaultInterval(in: .miles) == MaintenanceInterval(distance: 9_500, months: 12))
    }
}
