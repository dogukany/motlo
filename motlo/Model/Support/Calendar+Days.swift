//
//  Calendar+Days.swift
//  motlo
//
//  How motlo counts days: a day is stored at its noon, and months are added
//  keeping a month's last day the last day.
//

import Foundation

nonisolated extension Calendar {
    /// A day as motlo stores it: its noon. Midnight would read as the day before
    /// once the phone is in a time zone further west; noon stays the same day.
    func noon(of date: Date) -> Date {
        self.date(bySettingHour: 12, minute: 0, second: 0, of: startOfDay(for: date)) ?? date
    }

    /// `months` after `date`, a month's last day staying the last day: 31
    /// December is followed by 30 June, and that by 31 December, not 30.
    func date(byAddingMonths months: Int, keepingMonthEnd date: Date) -> Date {
        guard let moved = self.date(byAdding: .month, value: months, to: date) else { return date }
        guard let days = range(of: .day, in: .month, for: date),
              component(.day, from: date) == days.upperBound - 1,
              let end = range(of: .day, in: .month, for: moved)?.upperBound
        else { return moved }
        var components = dateComponents([.year, .month, .hour, .minute, .second], from: moved)
        components.day = end - 1
        return self.date(from: components) ?? moved
    }
}
