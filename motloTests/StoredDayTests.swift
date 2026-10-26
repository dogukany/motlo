//
//  StoredDayTests.swift
//  motloTests
//

import Foundation
import Testing
@testable import motlo

struct StoredDayTests {
    /// Written in one time zone and read in another, at any hour, a day stays
    /// that day: even sixteen hours apart, even across the date line.
    @Test(arguments: [
        ("Asia/Tokyo", "America/Los_Angeles"),
        ("Pacific/Kiritimati", "Pacific/Pago_Pago"),
        ("America/Los_Angeles", "Asia/Tokyo"),
        ("Europe/Istanbul", "Europe/Istanbul"),
    ])
    func aDayIsTheSameDayEverywhere(zones: (written: String, read: String)) throws {
        let written = try #require(TimeZone(identifier: zones.written))
        let read = try #require(TimeZone(identifier: zones.read))
        for hour in [0, 12, 23] {
            let typed = try date(2026, 10, 25, hour: hour, in: written)
            let shown = StoredDay.read(StoredDay.store(typed, in: written), in: read)
            #expect(day(of: shown, in: read) == [2026, 10, 25])
        }
    }

    @Test func aModelReadsBackTheDayItWasGiven() throws {
        let typed = try date(2026, 2, 28, hour: 23, in: .current)
        let stored = StoredDay.store(typed)
        #expect(day(of: StoredDay.read(stored), in: .current) == [2026, 2, 28])
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int, in zone: TimeZone) throws -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)))
    }

    private func day(of date: Date, in zone: TimeZone) -> [Int] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return [parts.year ?? 0, parts.month ?? 0, parts.day ?? 0]
    }
}
