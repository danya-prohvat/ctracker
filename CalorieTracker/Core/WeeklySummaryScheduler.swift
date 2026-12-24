import Foundation
import SwiftData
import UserNotifications

/// The one-a-week "your weekly summary is ready" notification (release 1.1):
/// on the first morning of the user's week (their own first weekday, 9:00),
/// for the week that just ended — only when that week has at least
/// `WeeklyReport.minLoggedDays` logged days and Reminders are on.
///
/// Local notifications cannot check conditions at delivery time, so the
/// notification for the running week is planned ahead on every `reschedule`
/// (scene activation and backgrounding, the Reminders switch, a language
/// change, the end of onboarding). Logging only happens in the app, so what
/// the last reschedule saw is final. Too few logged days → nothing is
/// planned and a stale request is removed. Never asks for permission: plans
/// only when notifications are already authorised.
enum WeeklySummaryScheduler {
    private static let idPrefix = "weeklySummary."
    /// Fire time on the first day of the week, minutes from midnight.
    static let fireMinutes = 9 * 60

    /// UserDefaults, per device: request id → the absolute moment it was
    /// planned for (see `apply`).
    private static let plannedKey = "weeklyReport.plannedFire"

    /// A request and the moment it fires in the time zone it was planned in.
    private typealias Planned = (request: UNNotificationRequest, fire: Date)

    /// Passes run one after another, so the last call always wins.
    @MainActor private static var lastPass: Task<Void, Never>?

    /// Replace whatever is pending with what the diary justifies right now.
    @MainActor
    static func reschedule(in context: ModelContext) {
        let settings = UserSettings.current(in: context)
        var enabled = settings.notificationsEnabled
        #if DEBUG
        // `-weeklyDebugRemindersOff 1`: take the "Reminders off" path for
        // this launch without touching the stored switch.
        if UserDefaults.standard.bool(forKey: "weeklyDebugRemindersOff") { enabled = false }
        #endif
        enqueue(enabled ? requests(now: Date(), in: context, settings: settings) : [])
    }

    /// Remove every pending weekly notification (switch off / delete all data).
    static func cancelAll() {
        // Every caller is on the main thread; joining the queue right away
        // keeps a `cancelAll` + `reschedule` pair in the order it was written.
        if Thread.isMainThread {
            MainActor.assumeIsolated { enqueue([]) }
        } else {
            Task { @MainActor in enqueue([]) }
        }
    }

    /// When the next summary could fire — for the Reminders screen, which
    /// shows the weekday and time in the app's language.
    static func nextFireDate(after now: Date = Date()) -> Date? {
        let calendar = Calendar.current
        guard let week = calendar.dateInterval(of: .weekOfYear, for: now) else { return nil }
        return fireDate(onDayStarting: week.end, calendar: calendar)
    }

    // MARK: - Planning

    /// Two weeks can owe a notification: the one that just ended (until its
    /// fire time on the first morning) and the running one (fires next week).
    @MainActor
    private static func requests(now: Date, in context: ModelContext,
                                 settings: UserSettings) -> [Planned] {
        let calendar = Calendar.current
        guard let nextWeekDay = calendar.date(byAdding: .day, value: 7, to: now) else { return [] }
        let weeks = [DayKey.string(from: now), DayKey.string(from: nextWeekDay)]
            .compactMap { TrendsMath.previousWeek(before: $0) }
        return weeks.compactMap { week in
            guard let end = DayKey.date(from: week.endKey),
                  let nextDay = calendar.date(byAdding: .day, value: 1, to: end),
                  let fire = fireDate(onDayStarting: nextDay, calendar: calendar), fire > now,
                  // Already read on this device — nothing left to announce.
                  !WeeklyReportWindow.isSeen(weekStartKey: week.startKey) else { return nil }
            // Same source as the card, so the numbers in the text match it.
            let period = TrendsMath.period(endingOn: week.endKey, days: 7, in: context, settings: settings)
            guard period.days.count >= WeeklyReport.minLoggedDays,
                  let average = period.averages?.avgCalories else { return nil }
            return (request(id: idPrefix + week.startKey, fire: fire, calendar: calendar,
                            days: period.days.count, average: average, languageCode: settings.languageCode), fire)
        }
    }

    private static func fireDate(onDayStarting day: Date, calendar: Calendar) -> Date? {
        calendar.date(bySettingHour: fireMinutes / 60, minute: fireMinutes % 60, second: 0, of: day)
    }

    private static func request(id: String, fire: Date, calendar: Calendar, days: Int,
                                average: Double, languageCode: String?) -> UNNotificationRequest {
        // The app's language, not the process one — and its plural rules.
        let bundle = AppLanguage.bundle(for: languageCode)
        let locale = AppLanguage.westernDigits(
            AppLanguage.effectiveOverride(for: languageCode).map(AppLanguage.overrideLocale) ?? .current)
        let kcal = Format.kcal(average.rounded())
        let content = UNMutableNotificationContent()
        // Title stays empty on purpose — iOS shows the app name instead.
        content.body = String(
            localized: "Your weekly summary is ready: \(days) days logged, \(kcal) kcal a day on average.",
            bundle: bundle, locale: locale
        )
        content.sound = .default
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
        return UNNotificationRequest(
            identifier: id, content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        )
    }

    // MARK: - Applying

    @MainActor
    private static func enqueue(_ requests: [Planned]) {
        let previous = lastPass
        lastPass = Task { @MainActor in
            await previous?.value
            await replacePending(with: requests)
        }
    }

    @MainActor
    private static func replacePending(with requests: [Planned]) async {
        let center = UNUserNotificationCenter.current()
        #if DEBUG
        await WeeklySummaryDebug.authorizeIfRequested(center)
        #endif
        // Everything that has to be awaited comes first: the pass also runs
        // on the way to the background, and a suspension between removing
        // and adding would leave nothing planned.
        let status = await center.notificationSettings().authorizationStatus
        let pending = await center.pendingNotificationRequests().map(\.identifier)
            .filter { $0.hasPrefix(idPrefix) }
        let allowed = status == .authorized || status == .provisional
        apply(allowed ? requests : [], pending: pending, center: center)
        #if DEBUG
        await WeeklySummaryDebug.printPending(center, prefix: idPrefix, planned: requests.count, status: status)
        #endif
    }

    /// Swaps the pending requests for `requests` in one go (synchronous on
    /// purpose). A week whose planned moment has passed was delivered and is
    /// never planned again — after a flight west 9:00 lies ahead once more.
    /// Still pending past that moment means the opposite: the trigger follows
    /// the local clock, so it moved with the traveller and stays plannable.
    @MainActor
    private static func apply(_ requests: [Planned], pending: [String], center: UNUserNotificationCenter) {
        let now = Date().timeIntervalSince1970
        let stored = UserDefaults.standard.dictionary(forKey: plannedKey) as? [String: Double] ?? [:]
        // Two weeks back is more than any time zone can bring up again.
        var planned = stored.filter { id, fire in
            fire <= now && fire > now - 14 * 86_400 && !pending.contains(id)
        }
        let new = requests.filter { planned[$0.request.identifier] == nil }
        let newIDs = Set(new.map(\.request.identifier))
        center.removePendingNotificationRequests(withIdentifiers: pending.filter { !newIDs.contains($0) })
        for item in new {
            // Same id = replaces the pending one.
            center.add(item.request, withCompletionHandler: nil)
            planned[item.request.identifier] = item.fire.timeIntervalSince1970
        }
        UserDefaults.standard.set(planned, forKey: plannedKey)
    }
}

#if DEBUG
/// Simulator checks (`simctl` cannot tap an alert or a switch):
/// `-weeklyDebugPrintNotification 1` prints the pending weekly request
/// (identifier, fire date, body) after every pass; `-weeklyDebugAuthorize 1`
/// takes provisional permission, which the system grants without an alert.
private enum WeeklySummaryDebug {
    static func authorizeIfRequested(_ center: UNUserNotificationCenter) async {
        guard UserDefaults.standard.bool(forKey: "weeklyDebugAuthorize") else { return }
        _ = try? await center.requestAuthorization(options: [.provisional, .alert, .sound])
    }

    static func printPending(_ center: UNUserNotificationCenter, prefix: String,
                             planned: Int, status: UNAuthorizationStatus) async {
        guard UserDefaults.standard.bool(forKey: "weeklyDebugPrintNotification") else { return }
        let pending = await center.pendingNotificationRequests().filter { $0.identifier.hasPrefix(prefix) }
        print("[WeeklySummary] pass: planned=\(planned) authorization=\(status.rawValue) pending=\(pending.count)")
        // Fixed pattern in local time, like the Scheduled notifications sheet.
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE yyyy-MM-dd HH:mm"
        for request in pending {
            let fire = (request.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate()
            let when = fire.map(formatter.string(from:)) ?? "no trigger date"
            print("[WeeklySummary] \(request.identifier) | fires \(when) | \(request.content.body)")
        }
    }
}
#endif
