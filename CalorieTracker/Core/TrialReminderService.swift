import Foundation
import UserNotifications

/// One local notification the day before a free trial converts (onboarding
/// v2 Stage 3). Scheduled ONLY after a successful trial purchase and only
/// when notifications are already allowed — it never asks for permission.
/// Cancelled when the entitlement is no longer a renewing trial (paid plan,
/// cancelled trial, expired), best-effort from the backend's customer info.
enum TrialReminderService {
    static let identifier = "trial.reminder"
    private static let fireHour = 12

    /// `trialDays` comes from the store product (never hardcoded). A trial
    /// shorter than two days has no "day before" to remind on.
    static func schedule(trialDays: Int, languageCode: String?) {
        guard trialDays >= 2 else { return }
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .authorized
                    || settings.authorizationStatus == .provisional else { return }
            let calendar = Calendar.current
            guard let day = calendar.date(byAdding: .day, value: trialDays - 1,
                                          to: calendar.startOfDay(for: Date())),
                  let fire = calendar.date(bySettingHour: fireHour, minute: 0, second: 0, of: day)
            else { return }
            let bundle = AppLanguage.bundle(for: languageCode)
            let content = UNMutableNotificationContent()
            content.title = String(localized: "Your free trial ends tomorrow", bundle: bundle)
            content.body = String(
                localized: "Keep Premium, or cancel in your subscription settings before it renews.",
                bundle: bundle
            )
            content.sound = .default
            let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            let request = UNNotificationRequest(
                identifier: identifier,
                content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            )
            center.removePendingNotificationRequests(withIdentifiers: [identifier])
            center.add(request)
        }
    }

    static func cancel() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [identifier])
    }
}
