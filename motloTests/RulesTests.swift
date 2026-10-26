//
//  RulesTests.swift
//  motloTests
//
//  The pure rules: amounts, quantities, typed numbers, months and due days.
//

import Foundation
import Testing
@testable import motlo

struct RulesTests {
    @Test func amountsRoundToTheirCurrency() throws {
        #expect(Amount.stored(try decimal("4200.50"), currency: "TRY") == 42_005_000)
        #expect(Amount.stored(try decimal("4200.555"), currency: "TRY") == 42_005_600)
        #expect(Amount.stored(try decimal("4200.4"), currency: "JPY") == 42_000_000)
        #expect(Amount.stored(try decimal("1.2345"), currency: "KWD") == 12_350)
        #expect(Amount.stored(try decimal("1000000000001"), currency: "USD") == 0)
        #expect(Amount.add(.max - 1, 5) == .max)
    }

    @Test func quantitiesAndUnitPrice() throws {
        #expect(Quantity.stored(try decimal("42.35")) == 42_350)
        #expect(Quantity.stored(0) == nil)
        #expect(Quantity.unitPrice(amount: 1_850 * Amount.scale, quantity: 42_350) == 436_836)
        #expect(Quantity.unitPrice(amount: 100, quantity: 0) == nil)
    }

    @Test func typedNumbersAreCleanedAndNeverGrouped() {
        let separator = NumberText.separator
        #expect(NumberText.clean("48.500", fractionDigits: 0) == "48500")
        #expect(NumberText.clean("12,345", fractionDigits: 2) == "12\(separator)34")
        #expect(NumberText.clean("1.2.3", fractionDigits: 2) == "1\(separator)23")
        #expect(NumberText.clean("١٢٣", fractionDigits: 0) == "123")
        #expect(NumberText.clean("1850ö75TL", fractionDigits: 0) == "185075")
        #expect(NumberText.clean("9999999999999", fractionDigits: 0).count == NumberText.maxWholeDigits)
        #expect(NumberText.positiveInt("0") == nil)
    }

    @Test func aMonthsLastDayStaysTheLastDay() throws {
        let calendar = Calendar(identifier: .gregorian)
        let december31 = try day(2025, 12, 31, calendar)
        #expect(calendar.date(byAddingMonths: 6, keepingMonthEnd: december31) == (try day(2026, 6, 30, calendar)))
        #expect(calendar.date(byAddingMonths: 1, keepingMonthEnd: try day(2026, 1, 31, calendar))
            == (try day(2026, 2, 28, calendar)))
        #expect(calendar.date(byAddingMonths: 1, keepingMonthEnd: try day(2026, 1, 15, calendar))
            == (try day(2026, 2, 15, calendar)))
    }

    @Test func dueDaysAndNotices() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Istanbul"))
        let morning = try day(2026, 10, 25, calendar, hour: 8)
        #expect(Due.daysLeft(until: try day(2026, 10, 24, calendar), now: morning, calendar: calendar) == -1)
        #expect(Due.status(daysLeft: 30) == .soon && Due.status(daysLeft: 31) == .upcoming)

        let car = UUID()
        let end = try day(2026, 11, 24, calendar)
        let items = [Due.Item(id: UUID(), vehicleID: car, end: end), Due.Item(id: UUID(), vehicleID: car, end: end)]
        let notices = Due.notices(for: items, now: morning, calendar: calendar)
        #expect(notices.map(\.daysBefore) == [30, 7, 1, 0])
        #expect(notices.allSatisfy { $0.itemIDs.count == 2 })
    }

    private func decimal(_ text: String) throws -> Decimal {
        try #require(Decimal(string: text))
    }

    private func day(_ year: Int, _ month: Int, _ day: Int, _ calendar: Calendar, hour: Int = 12) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)))
    }
}
