import Foundation

/// Features gated behind the premium purchase (spec §9).
enum PremiumFeature {
    /// The full micronutrient catalog beyond the free set — prefer
    /// `PremiumGate.isNutrientUnlocked(_:settings:)` for per-nutrient checks.
    case nutrients
    /// Calendar days older than the last 30 days.
    case deepHistory
    /// Trends over 30 and 90 days (the last 7 days are free) — release 1.1.
    case trends
    /// More saved meals than `PremiumGate.freeSavedMealLimit` — release 1.1.
    case savedMeals
}

/// Single source of truth for what the current user may access (spec §9).
/// The barcode scanner has a free daily allowance (owner decision
/// 2026-12-25, replaces "free and unlimited" of 2026-12-20): what counts as
/// a scan and where the lock shows is in `ScanAllowance`. No ads anywhere.
enum PremiumGate {
    /// Nutrients every user gets for free — deliberately the same set as the
    /// first-launch defaults (fiber, sugar, sodium, saturated fat): one
    /// product decision, one source of truth.
    static let freeNutrientIDs: Set<String> = NutrientCatalog.defaultEnabled

    /// Per-nutrient gate — delegates to `NutrientAccessPolicy` (free staples,
    /// the free key nutrient, or premium), the single source of truth.
    static func isNutrientUnlocked(_ nutrientID: String, settings: UserSettings) -> Bool {
        NutrientAccessPolicy.isUnlocked(nutrientID, settings: settings)
    }

    /// Premium status for banners / bookkeeping. Views read this instead of
    /// touching `settings.isPremium` directly, so the gate stays the single
    /// access point (spec §9).
    static func isPremium(settings: UserSettings) -> Bool {
        settings.isPremium
    }

    static func isUnlocked(_ feature: PremiumFeature, settings: UserSettings) -> Bool {
        if settings.isPremium { return true }
        switch feature {
        case .nutrients, .deepHistory, .trends, .savedMeals: return false
        }
    }

    /// Saved meals a free user may keep (user decision 2026-12-23).
    static let freeSavedMealLimit = 3

    /// Whether one more saved meal may be created. Existing meals are never
    /// taken away or locked — the gate is on creating, not on using.
    static func canCreateSavedMeal(existingCount: Int, settings: UserSettings) -> Bool {
        settings.isPremium || existingCount < freeSavedMealLimit
    }

    /// Barcode scans a free user gets per day (owner decision 2026-12-25).
    static let freeScansPerDay = 1

    /// `position` — the 0-based place of a found product among today's
    /// scans (`ScanAllowance`). The camera and the lookup are never blocked:
    /// a scan that is not free opens the paywall only when it is saved or
    /// logged.
    static func isScanFree(position: Int, settings: UserSettings) -> Bool {
        settings.isPremium || position < freeScansPerDay
    }

    /// Trend ranges: 7 days are free, 30 and 90 need premium.
    static let freeTrendsDays = 7

    static func isTrendsRangeUnlocked(days: Int, settings: UserSettings) -> Bool {
        settings.isPremium || days <= freeTrendsDays
    }

    /// Days of history the free plan shows, today included — the diary, the
    /// weight chart and the weigh-in list share this window.
    static let freeHistoryDays = 30

    /// True when a diary day is viewable: premium, or the day falls within the
    /// last `freeHistoryDays` days including today. Future days are never locked — deep history
    /// only gates the past. Comparison is lexicographic on "yyyy-MM-dd" keys,
    /// which matches chronological order.
    static func isDayUnlocked(dayKey: String, settings: UserSettings) -> Bool {
        if settings.isPremium { return true }
        guard let today = DayKey.date(from: DayKey.today),
              let cutoff = Calendar.current.date(byAdding: .day, value: -(freeHistoryDays - 1), to: today)
        else { return false }
        return dayKey >= DayKey.string(from: cutoff)
    }

    /// The single writer of `settings.isPremium`: mirrors a definitive
    /// entitlement verdict (purchase, restore, sync, DEBUG override). On a true
    /// premium→free transition the tracked-nutrient set is trimmed forward to
    /// the free set (spec §2.1 forward rule) — never on a plain launch for a
    /// user who was already free. Callers with no verdict (offline fetch
    /// failed) must not call this at all.
    static func applyEntitlement(_ isPremium: Bool, settings: UserSettings) {
        let lostPremium = settings.isPremium && !isPremium
        let gainedPremium = !settings.isPremium && isPremium
        settings.isPremium = isPremium
        if lostPremium { trimNutrientsToFreeSet(settings: settings) }
        // A new premium turns every key nutrient on, today forward (Stage 2).
        if gainedPremium { NutrientAccessPolicy.enableKeyNutrients(settings: settings) }
    }

    /// Intersect the current set with the free set (staples + the free key
    /// nutrient, `NutrientAccessPolicy.freeSet`) through the tracking log
    /// (baseline first, then record — past days keep what they tracked then).
    /// Free nutrients the user had switched off stay off, and stored goal
    /// overrides for trimmed nutrients are kept for a future re-enable.
    private static func trimNutrientsToFreeSet(settings: UserSettings) {
        let keep = NutrientAccessPolicy.freeSet(settings: settings)
        guard settings.enabledNutrients.contains(where: { !keep.contains($0) })
        else { return }
        settings.ensureNutrientTrackingBaseline()
        settings.enabledNutrients.removeAll { !keep.contains($0) }
        settings.recordNutrientTrackingChange()
    }
}
