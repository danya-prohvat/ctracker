import SwiftUI

/// Cards of the Trends tab, also the scroll anchors of the DEBUG
/// `-trendsScroll` launch argument.
enum TrendsSection: String {
    case calories, macros, weight, nutrients
}

/// Everything under the range picker for one loaded snapshot: the period's
/// dates, then either the four cards or — with nothing logged in the range —
/// the empty state. In a range that needs Premium the same cards are shown
/// locked (`\.trendsUnlock`): real data, blurred, under `TrendsLockedHero`
/// with the one unlock action.
struct TrendsSections: View {
    let snapshot: TrendsSnapshot
    let settings: UserSettings
    let todayKey: String
    let periodLabel: String
    let onUnlock: () -> Void

    private var period: TrendsPeriod { snapshot.period }
    private var isPremium: Bool { PremiumGate.isPremium(settings: settings) }

    /// The picked range needs Premium and there is something to tease.
    private var locked: Bool {
        !PremiumGate.isTrendsRangeUnlocked(days: snapshot.range.days, settings: settings)
    }

    var body: some View {
        VStack(spacing: 14) {
            Text(verbatim: periodLabel)
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.top, 12)
                .padding(.bottom, -2)

            if snapshot.isEmpty {
                TrendsEmptyState()
                if !snapshot.weights.isEmpty {
                    weightCard.environment(\.trendsUnlock, locked ? onUnlock : nil)
                }
            } else {
                Group {
                    if locked {
                        TrendsLockedHero(snapshot: snapshot, onUnlock: onUnlock)
                            .id(TrendsSection.calories)
                    } else {
                        TrendsCaloriesCard(snapshot: snapshot, calorieGoal: settings.calorieGoal)
                            .id(TrendsSection.calories)
                    }
                    if let averages = period.averages {
                        TrendsMacrosCard(averages: averages, goals: macroGoals)
                            .id(TrendsSection.macros)
                    }
                    // Locked, a card without data would blur a placeholder
                    // (and make free weight tracking look paid): leave it out.
                    if !locked || !snapshot.weights.isEmpty { weightCard }
                    if !locked || !period.shortfalls.isEmpty {
                        TrendsNutrientsCard(shortfalls: period.shortfalls,
                                            hasData: snapshot.hasNutrientData,
                                            onLockedTap: onUnlock)
                            .id(TrendsSection.nutrients)
                    }
                }
                .environment(\.trendsUnlock, locked ? onUnlock : nil)

                if !isPremium, !locked {
                    TrendsUpsellRow(action: onUnlock)
                        .padding(.top, 4)
                }
            }
        }
        .transition(.opacity)
    }

    private var weightCard: some View {
        TrendsWeightCard(points: snapshot.weights, unitSystem: settings.unitSystem,
                         targetKg: settings.profileTargetWeightKg,
                         start: period.startDate, end: period.endDate, todayKey: todayKey)
            .id(TrendsSection.weight)
    }

    private var macroGoals: CalendarStatGoals {
        CalendarStatGoals(calories: settings.calorieGoal, protein: settings.proteinGoal,
                          fat: settings.fatGoal, carbs: settings.carbGoal)
    }
}
