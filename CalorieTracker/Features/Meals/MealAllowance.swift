import SwiftUI

/// Where a user stands against the free saved-meal limit (three meals, more
/// with Premium). The rule itself lives in `PremiumGate`; this only shapes it
/// for the meal screens. The gate is on creating: meals that already exist
/// stay usable and editable whatever the plan.
struct MealAllowance {
    let isPremium: Bool
    let canCreate: Bool
    /// Meals counted against the free limit, never above it — a former
    /// Premium user with ten meals reads "3 of 3", not "10 of 3".
    let used: Int

    var limit: Int { PremiumGate.freeSavedMealLimit }

    init(count: Int, settings: UserSettings?) {
        isPremium = settings.map { PremiumGate.isPremium(settings: $0) } ?? false
        canCreate = settings.map {
            PremiumGate.canCreateSavedMeal(existingCount: count, settings: $0)
        } ?? true
        used = min(count, PremiumGate.freeSavedMealLimit)
    }
}

/// "2 of 3 free meals used" — the honest note next to a save action, shown
/// to free users only. The lock itself sits on the action above it.
struct MealAllowanceNote: View {
    let allowance: MealAllowance

    var body: some View {
        if !allowance.isPremium {
            Text("\(allowance.used) of \(allowance.limit) free meals used")
                .font(.footnote)
                .foregroundStyle(Theme.textTertiary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
    }
}
