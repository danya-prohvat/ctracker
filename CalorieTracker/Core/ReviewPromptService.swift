import Foundation
import StoreKit
import SwiftData
import UIKit

/// System App Store rating request (`AppStore.requestReview`), user decision
/// 2026-12-20 — replaces the calendar days since install (2026-07-21).
///
/// - Three counters (`ReviewCounter`): open days, logged days, green days,
///   each with its own thresholds (`ReviewMilestones`). A green day is
///   75–105 % of that day's calorie budget — the goal plus the day's stored
///   activity (`CalorieBudget`, release 1.1), like the rings.
/// - A fourth reason, weight progress (`ReviewWeightProgress`, owner's request
///   2026-12-24): the first kilogram toward the goal, a quarter and a half of
///   the way, the goal reached.
/// - Open-day trigger: ~1.5 s after the scene becomes active, only once the
///   user has a product or a diary entry. Logged/green triggers: ~1 s after a
///   log or an entry edit, once the sheet is gone. Weight trigger: ~1 s after
///   a typed weigh-in that moved the progress up a milestone.
/// - A threshold counts once the counter is equal or greater. A request that
///   can't be made right now doesn't burn: the threshold waits for the next
///   trigger. One request closes every threshold and milestone reached so far.
/// - At least 3 days between two requests, shared by all counters.
/// - After a Pro purchase: a request ~1.75 s after the paywall closes,
///   regardless of the pause — and it starts the pause.
/// - Never during onboarding or over a paywall, offer or any other sheet.
///
/// iOS still decides whether the dialog appears (max 3 per 365 days; always
/// in development builds, never in TestFlight).
@MainActor
enum ReviewPromptService {
    static let greenZone = 0.75...1.05
    /// Minimum pause between two requests, whatever triggered them.
    static let cooldown: TimeInterval = 3 * 24 * 60 * 60

    // Internal, not private: the DEBUG extension resets them.
    nonisolated static let lastRequestKey = "review.v2.lastRequestAt"
    nonisolated static let pendingPurchaseKey = "review.v2.pendingPurchase"

    // MARK: - Triggers

    /// Scene became active: today counts as an open day; the request check
    /// follows 1.5 s later.
    static func appBecameActive(in context: ModelContext) {
        ReviewPromptMigration.runIfNeeded(in: context)
        ReviewCounter.openDays.record(day: DayKey.today)
        schedule(after: .milliseconds(1500), in: context, requiresData: true)
    }

    /// An entry was logged or edited for `dayKey`: the day counts as logged,
    /// and as green when its total now sits in the green zone. The request
    /// check follows ~1 s later, once the logging sheet has closed.
    static func diaryChanged(dayKey: String, in context: ModelContext) {
        ReviewPromptMigration.runIfNeeded(in: context)
        ReviewCounter.loggedDays.record(day: dayKey)
        if isGreen(dayKey, in: context) {
            ReviewCounter.greenDays.record(day: dayKey)
        }
        schedule(after: .seconds(1), in: context, requiresData: false)
    }

    /// The person typed a weigh-in for `dayKey`; `levelBefore` is the weight
    /// milestone the card showed before the save. Only a weigh-in that is
    /// now the current weight and moved the level up is a moment to ask:
    /// the request check follows ~1 s later, once the log sheet has closed.
    /// A weigh-in that went the other way, a day filled in behind the newest
    /// weigh-in and an edit that changed nothing ask for nothing — not even
    /// for a threshold of the day counters that is waiting. Neither does the
    /// quiz weight onboarding saves on its way out: the flow is not finished
    /// at that moment, and its paywall follows.
    static func weightLogged(dayKey: String, levelBefore: Int, in context: ModelContext) {
        let settings = UserSettings.current(in: context)
        guard settings.onboardingCompleted else { return }
        ReviewWeightProgress.startOver(ifNewTarget: settings.profileTargetWeightKg)
        guard WeightStore.latest(in: context)?.dayKey == dayKey else { return }
        let level = ReviewWeightProgress.level(in: context)
        guard level > levelBefore else { return }
        ReviewPromptMigration.runIfNeeded(in: context)
        ReviewWeightProgress.record(level: level)
        schedule(after: .seconds(1), in: context, requiresData: false)
    }

    /// A Pro purchase (subscription or lifetime) succeeded on the paywall.
    /// The request waits for the paywall to close (`paywallClosed`); until it
    /// is made, it stays pending across triggers and launches.
    nonisolated static func notePurchase() {
        UserDefaults.standard.set(true, forKey: pendingPurchaseKey)
    }

    /// The paywall is gone: after a purchase, ask 1.75 s later.
    static func paywallClosed(in context: ModelContext) {
        guard UserDefaults.standard.bool(forKey: pendingPurchaseKey) else { return }
        schedule(after: .milliseconds(1750), in: context, requiresData: false)
    }

    // MARK: - Decision

    private static func schedule(after delay: Duration, in context: ModelContext, requiresData: Bool) {
        Task { @MainActor in
            try? await Task.sleep(for: delay)
            requestIfDue(in: context, requiresData: requiresData)
        }
    }

    /// The single decision point. Nothing is consumed unless a request is
    /// actually made, so a blocked or paused threshold waits for the next
    /// trigger instead of burning.
    private static func requestIfDue(in context: ModelContext, requiresData: Bool) {
        guard let scene = presentableScene(in: context) else { return }
        let defaults = UserDefaults.standard
        // The post-purchase request skips the pause and the other conditions.
        if !defaults.bool(forKey: pendingPurchaseKey) {
            guard !isPaused, hasPendingReason(in: context) else { return }
            if requiresData && !hasAnyData(in: context) { return }
        }
        defaults.set(false, forKey: pendingPurchaseKey)
        defaults.set(Date().timeIntervalSince1970, forKey: lastRequestKey)
        ReviewCounter.allCases.forEach { $0.consumeReached() }
        ReviewWeightProgress.consumeReached()
        AppStore.requestReview(in: scene)
    }

    /// The foreground scene, if the prompt may appear now: onboarding is
    /// finished and nothing modal is on screen — that covers the onboarding
    /// cover, every paywall and offer sheet, and any other sheet. A sheet
    /// that is already animating away doesn't block.
    private static func presentableScene(in context: ModelContext) -> UIWindowScene? {
        guard UserSettings.current(in: context).onboardingCompleted else { return nil }
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        guard let scene, let root = scene.keyWindow?.rootViewController else { return nil }
        if let modal = root.presentedViewController, !modal.isBeingDismissed { return nil }
        return scene
    }

    /// A counter threshold or a weight milestone waits for a request.
    private static func hasPendingReason(in context: ModelContext) -> Bool {
        ReviewCounter.allCases.contains(where: \.hasPending) || ReviewWeightProgress.hasPending(in: context)
    }

    private static var isPaused: Bool {
        let last = UserDefaults.standard.double(forKey: lastRequestKey)
        return last > 0 && Date().timeIntervalSince1970 - last < cooldown
    }

    private static func isGreen(_ dayKey: String, in context: ModelContext) -> Bool {
        let settings = UserSettings.current(in: context)
        let budget = CalorieBudget.total(
            goal: settings.calorieGoal,
            activeKcal: ActivityStore.activeKcal(on: dayKey),
            settings: settings
        )
        guard let budget, budget > 0 else { return false }
        let descriptor = FetchDescriptor<DiaryEntry>(predicate: #Predicate { $0.dayKey == dayKey })
        let eaten = ((try? context.fetch(descriptor)) ?? []).reduce(0) { $0 + $1.calories }
        return greenZone.contains(eaten / budget)
    }

    private static func hasAnyData(in context: ModelContext) -> Bool {
        var products = FetchDescriptor<Product>()
        products.fetchLimit = 1
        if ((try? context.fetchCount(products)) ?? 0) > 0 { return true }
        var entries = FetchDescriptor<DiaryEntry>()
        entries.fetchLimit = 1
        return ((try? context.fetchCount(entries)) ?? 0) > 0
    }
}
