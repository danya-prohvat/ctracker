import SwiftUI

/// Describes the smart-reminder schedule for the Settings UI. Times come from
/// the profile (onboarding v2 choice, else 14:00 / 20:00) and are formatted in
/// the app's language (env locale — `Text(date, format:)` would do the same,
/// but the row wants one interpolated sentence).
enum RemindersSchedule {
    /// One-line row subtitle: "At 14:00 and 20:00, only when needed".
    static func summary(settings: UserSettings, locale: Locale) -> Text {
        Text("At \(time(minutes: settings.lunchReminderMinutes, locale: locale)) and \(time(minutes: settings.dinnerReminderMinutes, locale: locale)), only when needed")
    }

    /// "14:00" / "2:00 PM" depending on the locale.
    static func time(minutes: Int, locale: Locale) -> String {
        let date = Calendar.current.date(
            bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()
        ) ?? Date()
        return date.formatted(
            Date.FormatStyle(date: .omitted, time: .shortened).locale(locale)
        )
    }
}
