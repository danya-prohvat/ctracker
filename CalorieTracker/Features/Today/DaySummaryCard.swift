import SwiftUI
import SwiftData

/// Prototype "variant B" summary card: big calorie ring with a "remaining"
/// column, a hairline, three macro mini-rings, and the vitamins & minerals
/// expander inside the same glass card.
///
/// Calories are judged against the day's budget — the goal plus that day's
/// stored activity (`CalorieBudget`, release 1.1) — and a day with a bonus
/// shows the sum as `CalorieBudgetRow`. Without a bonus (Health not connected,
/// no activity, or the preference off) the card is exactly the pre-1.1 one.
struct DaySummaryCard: View {
    let entries: [DiaryEntry]
    let settings: UserSettings?
    let isToday: Bool
    /// Local day key of the shown day — scopes the tracked-nutrient list to what
    /// was enabled on that day (spec §2.1) and picks that day's own activity.
    let dayKey: String

    #if DEBUG
    @Environment(\.modelContext) private var context
    #endif
    /// The day's stored activity (`DayActivity`, written by the Health sync).
    /// A live query, so a sync that lands while the screen is open moves the
    /// ring.
    @Query private var activity: [DayActivity]
    /// The activity the card draws: seeded from the query on appear, then
    /// follows it inside `withAnimation`, so the budget row fades in, the
    /// numbers roll and the cards below move in one motion.
    @State private var shownActiveKcal: Double?
    @State private var showPercents = false

    init(entries: [DiaryEntry], settings: UserSettings?, isToday: Bool, dayKey: String) {
        self.entries = entries
        self.settings = settings
        self.isToday = isToday
        self.dayKey = dayKey
        // Same pick as `ActivityStore.activeKcal(on:)`: the day's newest record.
        var descriptor = FetchDescriptor<DayActivity>(
            predicate: #Predicate { $0.dayKey == dayKey },
            sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        _activity = Query(descriptor)
    }

    private var storedActiveKcal: Double { activity.first?.activeKcal ?? 0 }
    private var activeKcal: Double { shownActiveKcal ?? storedActiveKcal }
    /// Calories the day's activity adds — zero when the preference is off.
    private var bonus: Double { CalorieBudget.bonus(activeKcal: activeKcal, settings: settings) }
    /// Goal + bonus: what the ring and the "remaining" number count against.
    private var budget: Double? {
        CalorieBudget.total(goal: settings?.calorieGoal, activeKcal: activeKcal, settings: settings)
    }

    /// The row fades in once the rings below have moved out of its place
    /// and is gone before they move back — a plain fade showed it through
    /// the macro rings for a few frames.
    private static let budgetRowTransition = AnyTransition.asymmetric(
        insertion: .opacity.combined(with: .offset(y: -8))
            .animation(.easeOut(duration: 0.24).delay(0.16)),
        removal: .opacity.animation(.easeOut(duration: 0.1))
    )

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
                CalorieRingView(consumed: calories, goal: budget)
                DayRemainingColumn(consumed: calories, budget: budget, isToday: isToday)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let goal = settings?.calorieGoal, let budget, bonus > 0 {
                CalorieBudgetRow(goal: goal, bonus: bonus, budget: budget)
                    .transition(Self.budgetRowTransition)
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
        .onAppear { shownActiveKcal = storedActiveKcal }
        .onChange(of: storedActiveKcal) { _, stored in
            withAnimation(.snappy(duration: 0.4)) { shownActiveKcal = stored }
        }
        #if DEBUG
        // `-debugActivityKcal <n>` / `-debugActivityCycle 1`: see ActivityDebugOverride.
        .task { if isToday { await ActivityDebugOverride.run(dayKey: dayKey, in: context) } }
        #endif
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
