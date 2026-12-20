import Foundation

/// "March 14" — or "March 14, 2027" when the date falls in another year —
/// in the app language (env locale). Shared by the pace step, the plan
/// headline and the personalised paywall.
enum GoalDateFormat {
    static func string(_ date: Date, locale: Locale, calendar: Calendar = .current) -> String {
        let sameYear = calendar.isDate(date, equalTo: Date(), toGranularity: .year)
        let style: Date.FormatStyle = sameYear
            ? .dateTime.day().month(.wide)
            : .dateTime.day().month(.wide).year()
        return date.formatted(style.locale(locale))
    }
}
