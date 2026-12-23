import Foundation
import SwiftData
import UserNotifications

/// Notification permission (user decision 2026-09-27): reminders are ON by
/// default, so the system prompt is asked once on activation, instead of
/// waiting for the Settings toggle. Only fires while the status is still
/// `.notDetermined` — that also covers installs created when the default was
/// OFF (the toggle was never turned on there, otherwise the status would be
/// determined). A refusal flips the shared toggle off so Settings reflects
/// reality; re-enabling goes through the denied → Open Settings path in
/// `SettingsGeneralCard`.
///
/// Onboarding v2 (2026-11-12) asks on its meal-times step instead, so the
/// startup prompt waits until onboarding is finished or skipped.
enum NotificationStartupPrompt {
    @MainActor
    static func requestIfNeeded(in context: ModelContext) async {
        let settings = UserSettings.current(in: context)
        guard settings.onboardingCompleted else { return }
        #if DEBUG
        // `-skipNotificationPrompt 1`: keeps the system alert out of
        // simulator screenshots (it cannot be dismissed from the shell).
        if UserDefaults.standard.bool(forKey: "skipNotificationPrompt") { return }
        #endif
        await requestIfUndetermined(settings: settings, in: context)
    }

    /// Shows the system prompt when the status is still undetermined; any
    /// other status leaves the toggle alone. A grant plans both series right
    /// away. Shared by the startup path and the onboarding meal-times step.
    @MainActor
    static func requestIfUndetermined(settings: UserSettings, in context: ModelContext) async {
        let center = UNUserNotificationCenter.current()
        guard await center.notificationSettings().authorizationStatus == .notDetermined else { return }
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        settings.notificationsEnabled = granted
        try? context.save()
        guard granted else { return }
        MealReminderScheduler.reschedule(in: context)
        WeeklySummaryScheduler.reschedule(in: context)
        ReengagementNotificationService.reschedule(in: context)
    }
}
