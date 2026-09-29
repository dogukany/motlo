//
//  DueDisplay.swift
//  motlo
//
//  How far away a date reads, and how long a period is, in the owner's words.
//

import Foundation
import MotloDomain

extension Remaining {
    /// "12 days", "4 months", "Tomorrow", "3 days late".
    var text: String {
        switch self {
        case let .overdue(days): String(localized: "\(days) days late")
        case .today: String(localized: "Today")
        case .tomorrow: String(localized: "Tomorrow")
        case let .days(days): String(localized: "\(days) days")
        case let .months(months): String(localized: "\(months) months")
        }
    }
}

extension RenewalPeriod {
    /// "1 year", "6 months", "104 days".
    var text: String {
        switch self {
        case let .months(months) where months % 12 == 0: String(localized: "\(months / 12) years")
        case let .months(months): String(localized: "\(months) months")
        case let .days(days): String(localized: "\(days) days")
        }
    }
}
