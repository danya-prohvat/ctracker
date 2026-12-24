import Foundation
import SwiftData

/// Singleton of user preferences & daily goals (spec §1, §5). Fetched-or-created
/// via `UserSettings.current(in:)` (see UserSettings+Store.swift); the body
/// profile and quiz answers are written through UserSettings+Profile.swift.
@Model
final class UserSettings {
    var id: UUID = UUID()

    // Daily goals. nil = not set → show consumed without a progress indicator (spec §2.5).
    var calorieGoal: Double? = 2000
    var proteinGoal: Double? = 150
    var fatGoal: Double? = 67
    var carbGoal: Double? = 200

    /// Enabled micronutrient ids. Default: the free set — fiber, sugar,
    /// sodium, saturated fat.
    var enabledNutrients: [String] = Array(NutrientCatalog.defaultEnabled)
    /// Per-nutrient goal overrides (id → value). Missing → NutrientDef.defaultDV.
    var nutrientGoalOverrides: [String: Double] = [:]
    /// Frozen history of when the tracked-nutrient set changed — one entry per day
    /// it changed (see `NutrientTrackingChange`). Empty on legacy installs, where
    /// callers fall back to `enabledNutrients`. Lets a past day show the nutrients
    /// tracked *then*, so changing the set later never rewrites history (spec §2.1).
    var nutrientTrackingLog: [NutrientTrackingChange] = []

    private var unitSystemRaw: String = UnitSystem.metric.rawValue
    /// nil = follow system language.
    var languageCode: String? = nil

    var netCarbsEnabled: Bool = false
    /// The single reminders toggle (user decision 2026-07-21): covers both the
    /// smart meal reminders (`MealReminderScheduler`) and the re-engagement
    /// series (`ReengagementNotificationService`). ON by default (user
    /// decision 2026-09-27); the system permission is asked on onboarding's
    /// reminder-times step, or on the first activation after onboarding
    /// (`NotificationStartupPrompt`); a refusal flips this off.
    var notificationsEnabled: Bool = true
    /// Smart-reminder times chosen in onboarding v2, minutes from midnight.
    /// nil = the original 14:00 / 20:00 (`MealReminderScheduler` defaults).
    var reminderLunchMinutes: Int? = nil
    var reminderDinnerMinutes: Int? = nil
    /// ON by default (user decision 2026-09-12) — free feature, silent local
    /// fallback when the iCloud account is unavailable.
    var iCloudSyncEnabled: Bool = true

    /// Legacy welcome-pool counter (2026-08-03 … 2026-10-19). Unused since
    /// scanning became unlimited; kept so the released schema / CloudKit
    /// record stays unchanged.
    var scanCount: Int = 0
    /// Legacy daily counter of the rewarded-ad scan toll (2026-10-19 …
    /// 2026-12-20). Unused since ads were removed; kept so the released
    /// schema / CloudKit record stays unchanged — do not read.
    var dailyScanCount: Int = 0
    var dailyScanDayKey: String? = nil

    var onboardingCompleted: Bool = false
    /// Resume point if onboarding is interrupted (spec §8): an
    /// `OnboardingStep` raw value written by flow `onboardingFlowVersion`.
    var onboardingStep: Int = 0
    /// Which step numbering `onboardingStep` belongs to (`OnboardingStep.flowVersion`).
    /// A stored step from an older flow restarts at Welcome, answers kept.
    var onboardingFlowVersion: Int = 0

    // Body profile — the last answers given in onboarding or the goals
    // calculator (user decision 2026-09-28, overrides spec §8 "raw answers
    // are never stored"): both screens reopen prefilled from here. nil =
    // never answered. Written only via `updateBodyProfile`. The weight also
    // follows the newest weigh-in typed in the app — never one read from
    // Apple Health (`WeightStore`); the forms that open with "the current
    // weight" ask `WeightStore.currentKg`.
    private var profileSexRaw: String? = nil
    var profileAge: Int? = nil
    var profileHeightCm: Double? = nil
    var profileWeightKg: Double? = nil
    private var profileActivityRaw: String? = nil
    var profileTargetWeightKg: Double? = nil

    // Onboarding v2 quiz answers (2026-11-12), written via `updateQuizAnswers`.
    private var profileGoalRaw: String? = nil
    /// Chosen pace, kg per week; nil = never chosen (calculator default).
    var profileWeeklyPaceKg: Double? = nil
    /// Legacy: the "What's the occasion?" step was removed 2026-12-21 — never
    /// read or written again, only cleared by "Delete all data". Kept because
    /// the field is in the CloudKit Production schema.
    var profileEventRaw: String? = nil
    /// `OnboardingObstacle` raw values, in catalog order.
    var profileObstacles: [String] = []
    private var profileDietRaw: String? = nil
    /// `NutrientFocus` raw values in the order picked (max 3), Stage 2.
    var profileFocuses: [String] = []
    /// Key nutrient ids derived from the focuses (`KeyNutrientMapper`), max 5,
    /// written together with the focuses by `NutrientAccessPolicy.saveFocuses`.
    var keyNutrientIDs: [String] = []

    /// "Add activity calories" (release 1.1): the day's active energy from
    /// Apple Health raises the calorie budget (`CalorieBudget`). On by default;
    /// it has no effect until Health is connected and a day has activity.
    var addActivityCalories: Bool = true

    /// Local mirror of the RevenueCat premium entitlement, kept in sync by
    /// `PurchaseService.syncEntitlement()` on every scene activation. The rest
    /// of the app reads it only through `PremiumGate`.
    var isPremium: Bool = false

    var unitSystem: UnitSystem {
        get { UnitSystem(rawValue: unitSystemRaw) ?? .metric }
        set { unitSystemRaw = newValue.rawValue }
    }

    var profileSex: CalcSex? {
        get { profileSexRaw.flatMap(CalcSex.init(rawValue:)) }
        set { profileSexRaw = newValue?.rawValue }
    }

    var profileActivity: CalcActivity? {
        get { profileActivityRaw.flatMap(CalcActivity.init(rawValue:)) }
        set { profileActivityRaw = newValue?.rawValue }
    }

    var profileGoal: CalcGoalDirection? {
        get { profileGoalRaw.flatMap(CalcGoalDirection.init(rawValue:)) }
        set { profileGoalRaw = newValue?.rawValue }
    }

    var profileDiet: DietType? {
        get { profileDietRaw.flatMap(DietType.init(rawValue:)) }
        set { profileDietRaw = newValue?.rawValue }
    }

    init() {}
}
