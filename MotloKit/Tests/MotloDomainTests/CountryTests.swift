import MotloDomain
import Testing

@Suite("Country")
struct CountryTests {
    /// Every country works from its region; nothing is written per country.
    @Test(arguments: zip(["tr", "DE", "JP", "BR"], ["TRY", "EUR", "JPY", "BRL"]))
    func currencyComesFromTheRegion(code: String, currency: String) {
        let country = Country(code: code)
        #expect(country.code == code.uppercased())
        #expect(country.currencyCode == currency)
        #expect(country.distanceUnit == .kilometers)
    }

    @Test(arguments: ["GB", "US"])
    func milesCountries(code: String) {
        #expect(Country(code: code).distanceUnit == .miles)
    }

    @Test func onlyTurkishPlatesHaveABand() {
        #expect(Country(code: "TR").plateBandCode == "TR")
        #expect(Country(code: "DE").plateBandCode == nil)
    }

    @Test func mileIntervalsAreRounded() {
        #expect(MaintenanceItem.engineOil.defaultInterval(in: .miles) == MaintenanceInterval(distance: 9_500, months: 12))
    }
}
