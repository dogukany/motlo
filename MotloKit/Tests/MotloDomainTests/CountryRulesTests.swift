import Foundation
import MotloDomain
import Testing

@Suite("Ülke kuralları")
struct CountryRulesTests {
    @Test func turkeyUsesLocalTerms() {
        let rules = Countries.rules(for: "tr")
        #expect(rules.countryCode == "TR")
        #expect(rules.currencyCode == "TRY")
        #expect(String(localized: rules.name(for: .tax, coverage: nil)) == "Vehicle tax (MTV)")
        #expect(String(localized: rules.name(for: .insurance, coverage: .comprehensive)) == "Kasko")
    }

    @Test func turkishTaxDeadlinesAreEndOfJanuaryAndJuly() {
        let deadlines = TurkeyRules().taxDeadlines(from: Fixture.date("2026-02-01"), to: Fixture.date("2027-12-31"),
                                                    calendar: Fixture.calendar)
        #expect(deadlines.compactMap(Fixture.day) == ["2026-07-31", "2027-01-31", "2027-07-31"])
    }

    @Test(arguments: ["GB", "US"])
    func milesCountries(code: String) {
        #expect(Countries.rules(for: code).distanceUnit == .miles)
    }

    @Test func genericRulesInventNothing() {
        let rules = Countries.rules(for: "DE")
        #expect(rules.taxInstallmentMonths.isEmpty)
        #expect(rules.suggestedInspection(firstRegistration: .now, after: .now, calendar: Fixture.calendar) == nil)
        #expect(rules.currencyCode == "EUR")
        #expect(String(localized: rules.name(for: .insurance, coverage: .comprehensive)) == "Comprehensive insurance")
    }

    @Test func mileIntervalsAreRounded() {
        #expect(Countries.rules(for: "GB").defaultInterval(for: .engineOil) == MaintenanceInterval(distance: 9_500, months: 12))
    }
}
