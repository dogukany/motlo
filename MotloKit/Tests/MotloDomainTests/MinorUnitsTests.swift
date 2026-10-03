import Foundation
import MotloDomain
import Testing

struct MinorUnitsTests {
    @Test(arguments: [
        ("12.34", 2, 1234),
        ("12.345", 2, 1235),
        ("-12.345", 2, -1235),
        ("1500", 0, 1500),
        ("1.2345", 3, 1235),
        ("0", 2, 0),
    ])
    func convertsToMinorUnits(amount: String, digits: Int, minor: Int) throws {
        let decimal = try #require(Decimal(string: amount, locale: Locale(identifier: "en_US_POSIX")))
        #expect(MinorUnits.from(decimal, fractionDigits: digits) == minor)
    }

    @Test func roundTrips() {
        for minor in [0, 1, 99, 1234, 420_000] {
            let decimal = MinorUnits.decimal(minor, fractionDigits: 2)
            #expect(MinorUnits.from(decimal, fractionDigits: 2) == minor)
        }
    }

    @Test func fractionDigitsComeFromTheCurrency() {
        #expect(MinorUnits.fractionDigits(currency: "TRY") == 2)
        #expect(MinorUnits.fractionDigits(currency: "EUR") == 2)
        #expect(MinorUnits.fractionDigits(currency: "JPY") == 0)
    }

    @Test func zeroDigitCurrencyStaysWhole() {
        let digits = MinorUnits.fractionDigits(currency: "JPY")
        #expect(MinorUnits.from(1500, fractionDigits: digits) == 1500)
        #expect(MinorUnits.decimal(1500, fractionDigits: digits) == 1500)
    }

    @Test func wholeAmountsHaveNoFraction() {
        #expect(MinorUnits.isWhole(420_000, fractionDigits: 2))
        #expect(!MinorUnits.isWhole(420_050, fractionDigits: 2))
        #expect(MinorUnits.isWhole(1501, fractionDigits: 0))
    }

    @Test func categoryRawValuesAreStable() {
        // Stored in the database and synced; renaming one orphans existing expenses.
        #expect(ExpenseCategory.allCases.map(\.rawValue)
            == ["fuel", "maintenance", "repair", "insurance", "tax", "parking", "other"])
    }
}
