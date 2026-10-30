import Foundation
import MotloKit

extension DistanceUnit {
    var title: LocalizedStringResource {
        switch self {
        case .kilometers: "Kilometers"
        case .miles: "Miles"
        }
    }
}

extension Date {
    /// "7 Eki", with the year when it isn't this year.
    var short: String {
        Calendar.current.isDate(self, equalTo: .now, toGranularity: .year)
            ? formatted(.dateTime.day().month(.abbreviated))
            : formatted(.dateTime.day().month(.abbreviated).year())
    }

    /// "Today", "Yesterday", or the day itself: a day as a title.
    var dayTitle: String {
        let calendar = Calendar.current
        if calendar.isDateInToday(self) { return String(localized: "Today") }
        if calendar.isDateInYesterday(self) { return String(localized: "Yesterday") }
        if calendar.isDate(self, equalTo: .now, toGranularity: .year) { return formatted(.dateTime.day().month(.wide)) }
        return formatted(.dateTime.day().month(.wide).year())
    }
}
