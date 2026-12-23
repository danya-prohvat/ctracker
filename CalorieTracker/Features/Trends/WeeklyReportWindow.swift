import Foundation

/// When the weekly card is on offer and how it goes away. Remembered per
/// device (UserDefaults, like the review-prompt state) — on purpose not in
/// the synced model: "seen on the iPhone" says nothing about the iPad.
///
/// The card is offered for the first `daysOffered` days of a new week, so a
/// Tuesday or Wednesday opener still sees it and it never sits there all
/// week. Opening the report marks the week as seen: the card stays for the
/// rest of that day (closing the sheet must not pull it from under the
/// finger, and a second look is one tap away) and is gone from the next day.
enum WeeklyReportWindow {
    static let daysOffered = 3

    /// `@AppStorage` keys — the card reads them so it reacts to `markSeen`.
    static let seenWeekKey = "weeklyReport.seenWeekStart"
    static let seenDayKey = "weeklyReport.seenOnDay"

    /// `seenWeekStart` / `seenOnDay` are the stored values (the card passes
    /// its `@AppStorage` copies). `weekEndKey` is the reported week's last
    /// day, so the new week's first day is one day after it.
    static func isOffered(weekStartKey: String, weekEndKey: String, todayKey: String,
                          seenWeekStart: String, seenOnDay: String) -> Bool {
        guard let end = DayKey.date(from: weekEndKey) else { return false }
        // Compared as day keys, not as a day count between two dates: where
        // DST skips midnight a local day starts at 01:00, and "days between"
        // would come out one short for the whole window.
        let offeredDays = (1...daysOffered).compactMap { offset in
            Calendar.current.date(byAdding: .day, value: offset, to: end).map { DayKey.string(from: $0) }
        }
        guard offeredDays.contains(todayKey) else { return false }
        return seenWeekStart != weekStartKey || seenOnDay == todayKey
    }

    static func markSeen(weekStartKey: String, on todayKey: String) {
        UserDefaults.standard.set(weekStartKey, forKey: seenWeekKey)
        UserDefaults.standard.set(todayKey, forKey: seenDayKey)
    }

    /// The report of that week was opened on this device — the scheduler
    /// drops a still-pending "summary is ready" for it.
    static func isSeen(weekStartKey: String) -> Bool {
        UserDefaults.standard.string(forKey: seenWeekKey) == weekStartKey
    }
}
