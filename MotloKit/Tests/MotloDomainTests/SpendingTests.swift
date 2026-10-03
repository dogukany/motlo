import Foundation
import MotloDomain
import Testing

struct SpendingTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return calendar
    }()

    private func day(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    private func entry(_ amount: Int, _ date: Date, _ category: ExpenseCategory = .fuel,
                       currency: String = "TRY") -> SpendingEntry {
        SpendingEntry(date: date, amountMinor: amount, currencyCode: currency, category: category)
    }

    @Test func totalsKeepCurrenciesApart() {
        let totals = Spending.totals([
            entry(100, day(2026, 10, 1)),
            entry(250, day(2026, 10, 2)),
            entry(40, day(2026, 10, 2), currency: "EUR"),
        ])
        #expect(totals == ["TRY": 350, "EUR": 40])
    }

    @Test func monthsRunNewestFirstWithTheirOwnTotals() {
        let entries = [
            entry(100, day(2026, 9, 3)),
            entry(200, day(2026, 10, 1)),
            entry(300, day(2026, 9, 28)),
            entry(50, day(2026, 10, 1), currency: "EUR"),
        ]
        let months = Spending.months(entries, calendar: calendar) { $0 }
        #expect(months.map(\.start) == [day(2026, 10, 1, hour: 0), day(2026, 9, 1, hour: 0)])
        #expect(months[0].totals == ["TRY": 200, "EUR": 50])
        #expect(months[1].items.map(\.amountMinor) == [300, 100])
        #expect(months[1].totals == ["TRY": 400])
    }

    @Test func aLateEveningExpenseStaysInItsOwnMonth() {
        let months = Spending.months([entry(100, day(2026, 9, 30, hour: 23, minute: 30))], calendar: calendar) { $0 }
        #expect(months.map(\.start) == [day(2026, 9, 1, hour: 0)])
    }

    @Test func sameDayItemsKeepTheirGivenOrder() {
        let date = day(2026, 10, 1)
        let months = Spending.months([entry(1, date), entry(2, date), entry(3, date)], calendar: calendar) { $0 }
        #expect(months[0].items.map(\.amountMinor) == [1, 2, 3])
    }

    @Test func noItemsMakeNoMonths() {
        #expect(Spending.months([SpendingEntry](), calendar: calendar) { $0 }.isEmpty)
    }

    @Test func withinPicksTheMonthOrTheYear() {
        let entries = [entry(100, day(2026, 10, 2)), entry(200, day(2026, 9, 30)), entry(300, day(2025, 10, 2))]
        let october = Spending.within(entries, same: .month, as: day(2026, 10, 15), calendar: calendar)
        let year = Spending.within(entries, same: .year, as: day(2026, 1, 1), calendar: calendar)
        #expect(october.map(\.amountMinor) == [100])
        #expect(year.map(\.amountMinor) == [100, 200])
    }

    @Test func breakdownShowsTheTopThreeAndFoldsTheRestIntoOther() {
        let date = day(2026, 5, 1)
        let entries = [
            entry(500, date, .fuel),
            entry(400, date, .insurance),
            entry(300, date, .maintenance),
            entry(200, date, .parking),
            entry(100, date, .other),
            entry(999, date, .tax, currency: "EUR"),
        ]
        #expect(Spending.breakdown(entries, currency: "TRY") == [
            CategoryShare(category: .fuel, amountMinor: 500),
            CategoryShare(category: .insurance, amountMinor: 400),
            CategoryShare(category: .maintenance, amountMinor: 300),
            CategoryShare(category: .other, amountMinor: 300),
        ])
    }

    @Test func breakdownBreaksTiesInCategoryOrder() {
        let date = day(2026, 5, 1)
        let shares = Spending.breakdown([entry(100, date, .tax), entry(100, date, .fuel)], currency: "TRY")
        #expect(shares.map(\.category) == [.fuel, .tax])
    }

    @Test func fewCategoriesNeedNoOther() {
        let date = day(2026, 5, 1)
        let shares = Spending.breakdown([entry(100, date, .fuel), entry(50, date, .fuel), entry(70, date, .tax)],
                                        currency: "TRY")
        #expect(shares == [CategoryShare(category: .fuel, amountMinor: 150), CategoryShare(category: .tax, amountMinor: 70)])
    }

    @Test func breakdownOfNothingIsEmpty() {
        #expect(Spending.breakdown([], currency: "TRY").isEmpty)
    }
}
