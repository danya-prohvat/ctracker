import Foundation

/// Where a paywall is shown from. The raw value is the `paywallId` RevenueCat
/// receives with the impression (`PaywallImpressions`), so it is a stable
/// name: never rename one, the charts group by it. A new place that shows
/// the paywall gets a new case — `PaywallView` cannot be built without one.
enum PaywallPlacement: String {
    /// Full-screen paywall right after onboarding.
    case onboarding
    /// Locked key nutrient on the "Your plan" step of onboarding.
    case onboardingPlan = "onboarding_plan"
    /// The Pro row at the top of Settings.
    case settings
    /// Goals & nutrients: the "Track all nutrients" card or a locked switch.
    case nutrientGoals = "nutrient_goals"
    /// A locked row in "Key nutrients" of a day (Today or a past day).
    case keyNutrients = "key_nutrients"
    /// The last-logged-day card on Today, when that day is past 30 days.
    case previousDay = "previous_day"
    /// Calendar: a locked day, "Unlock history", a locked nutrient average.
    case calendar = "calendar_history"
    /// Weight chart and list beyond 30 days.
    case weight = "weight_history"
    /// Trends: the 30- and 90-day ranges and locked nutrient rows.
    case trends
    /// The green strip under the "Your week" card on Today.
    case weeklyTeaser = "weekly_teaser"
    /// A locked nutrient row inside the weekly report.
    case weeklyReport = "weekly_report"
    /// "Save as meal" under a day's list, past the free meals.
    case mealsDay = "meals_limit_day"
    /// "New meal" in Add food, past the free meals.
    case mealsAddFood = "meals_limit_add_food"
    /// Saving on the new-meal page in Add food, past the free meals.
    case mealsSave = "meals_limit_save"
    /// Saving or logging a scanned product past the free daily scan.
    case scanLimit = "scan_limit"
}
