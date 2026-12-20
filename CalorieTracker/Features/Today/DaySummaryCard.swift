import SwiftUI
import SwiftData

/// Prototype "variant B" summary card: big calorie ring with a "remaining"
/// column, a hairline, three macro mini-rings, and the vitamins & minerals
/// expander inside the same glass card.
struct DaySummaryCard: View {
    let entries: [DiaryEntry]
    let settings: UserSettings?
    let isToday: Bool
    /// Local day key of the shown day — scopes the tracked-nutrient list to what
    /// was enabled on that day (spec §2.1).
    let dayKey: String

    @State private var showPercents = false

    private var calories: Double { entries.reduce(0) { $0 + $1.calories } }
    private var protein: Double { entries.reduce(0) { $0 + $1.protein } }
    private var fat: Double { entries.reduce(0) { $0 + $1.fat } }
    private var carbs: Double { entries.reduce(0) { $0 + $1.carbs } }
    /// Fiber total for net carbs. Nil = no entry has fiber data (missing ≠ 0 —
    /// net carbs would silently equal total carbs); an empty day is a real 0.
    private var fiber: Double? {
        if entries.isEmpty { return 0 }
        let values = entries.compactMap { $0.microValue("fiber") }
        return values.isEmpty ? nil : values.reduce(0, +)
    }

    /// Derived metric (spec §6): tapping the mini-rings flips them between
    /// grams-vs-goal and the % of calories split. Nil = grams mode; gated on
    /// macro calories (not logged kcal), so a kcal-only entry can't produce a
    /// meaningless 0/0/0 split.
    private var macroPercents: (p: Int, f: Int, c: Int)? {
        guard showPercents,
              NutritionMath.calories(protein: protein, fat: fat, carbs: carbs) > 0
        else { return nil }
        return NutritionMath.macroCaloriePercents(protein: protein, fat: fat, carbs: carbs)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 18) {
                CalorieRingView(consumed: calories, goal: settings?.calorieGoal)
                remainingColumn
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Rectangle()
                .fill(Theme.separator)
                .frame(height: 1)

            MacroRingsView(
                protein: MacroValue(titleKey: "Protein", consumed: protein,
                                    goal: settings?.proteinGoal,
                                    caloriePercent: macroPercents?.p),
                fat: MacroValue(titleKey: "Fat", consumed: fat,
                                goal: settings?.fatGoal,
                                caloriePercent: macroPercents?.f),
                carbs: MacroValue(titleKey: "Carbs", consumed: carbs,
                                  goal: settings?.carbGoal,
                                  caloriePercent: macroPercents?.c)
            )
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(.snappy) { showPercents.toggle() }
            }
            .sensoryFeedback(.selection, trigger: showPercents)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Switches between grams and share of calories")

            if settings?.netCarbsEnabled == true {
                Group {
                    if let fiber {
                        Text("Net carbs: \(Format.grams(NutritionMath.netCarbs(carbs: carbs, fiber: fiber)))")
                    } else {
                        Text("Net carbs: —")
                    }
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(Theme.textSecondary)
                .frame(maxWidth: .infinity)
            }

            // Key nutrients from the chosen focuses (Stage 2): always open,
            // above the collapsed full list; teaser rows open the paywall.
            if let settings, !settings.keyNutrientIDs.isEmpty {
                KeyNutrientsSection(entries: entries, settings: settings)
            }

            if let settings, !settings.enabledNutrientIDs(on: dayKey).isEmpty {
                VitaminsMineralsSection(entries: entries, settings: settings, dayKey: dayKey)
            }
        }
        .padding(22)
        .glassCard()
    }

    @ViewBuilder
    private var remainingColumn: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Calories")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
            if let goal = settings?.calorieGoal {
                let remaining = goal - calories
                Text(Format.kcal(abs(remaining)))
                    .font(.stat(.title))
                    .foregroundStyle(remaining >= 0 ? Theme.textPrimary : Theme.destructive)
                    .contentTransition(.numericText())
                Group {
                    if remaining >= 0 {
                        if isToday {
                            Text("remaining today")
                        } else {
                            Text("remaining that day")
                        }
                    } else {
                        if isToday {
                            Text("over today")
                        } else {
                            Text("over that day")
                        }
                    }
                }
                .font(.footnote.weight(.medium))
                .foregroundStyle(Theme.textSecondary)
            } else {
                Text(Format.kcal(calories))
                    .font(.stat(.title))
                    .foregroundStyle(Theme.textPrimary)
                if isToday {
                    Text("eaten today")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Theme.textSecondary)
                } else {
                    Text("eaten that day")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
        }
    }
}

#Preview {
    DaySummaryPreviewHost()
        .modelContainer(PreviewData.container)
}

private struct DaySummaryPreviewHost: View {
    @Environment(\.modelContext) private var context
    @Query private var entries: [DiaryEntry]

    var body: some View {
        ZStack {
            AppBackground()
            DaySummaryCard(
                entries: entries,
                settings: UserSettings.current(in: context),
                isToday: true,
                dayKey: DayKey.today
            )
            .padding(20)
        }
    }
}
