import SwiftUI

/// Average macro picture of the period: the split of calories as the Goals
/// screen's three-arc ring, and per macro its share plus the average grams
/// against the daily goal. The ring keeps the macro colours; the progress
/// bars carry the neutral / green / amber status of a retrospective surface
/// (`CalendarRingState`), like the Calendar's average cards.
struct TrendsMacrosCard: View {
    let averages: CalendarPeriodStats
    let goals: CalendarStatGoals

    private struct Macro: Identifiable {
        let id: Int
        let title: LocalizedStringKey
        let color: Color
        let average: Double
        let goal: Double?
        let percent: Int
    }

    private var macros: [Macro] {
        let pct = NutritionMath.macroCaloriePercents(
            protein: averages.avgProtein, fat: averages.avgFat, carbs: averages.avgCarbs
        )
        return [
            Macro(id: 0, title: "Protein", color: Theme.protein,
                  average: averages.avgProtein, goal: goals.protein, percent: pct.p),
            Macro(id: 1, title: "Fat", color: Theme.fat,
                  average: averages.avgFat, goal: goals.fat, percent: pct.f),
            Macro(id: 2, title: "Carbs", color: Theme.carbs,
                  average: averages.avgCarbs, goal: goals.carbs, percent: pct.c),
        ]
    }

    var body: some View {
        TrendsCard(icon: "chart.pie.fill", tint: TrendsTint.macros, title: "Macros", trailing: {
            Text("Avg per day")
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
                .lineLimit(1)
        }) {
            // Side by side while the longest macro name fits next to the
            // ring; otherwise (German on a small phone, large type) stacked.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 22) {
                    ring.frame(width: 108, height: 108)
                    rows
                }
                VStack(spacing: 20) {
                    ring.frame(width: 120, height: 120)
                    rows
                }
            }
        }
    }

    /// Pinned to LTR: under RTL the ring's start would otherwise swing from
    /// 12 to 6 o'clock (SwiftUI mirrors its rotation), and the ring is
    /// documented as "starts at 12, not mirrored".
    private var ring: some View {
        MacroSplitRing(protein: averages.avgProtein, fat: averages.avgFat,
                       carbs: averages.avgCarbs, lineWidth: 13)
            .environment(\.layoutDirection, .leftToRight)
    }

    private var rows: some View {
        VStack(spacing: 14) {
            ForEach(macros) { macro in
                row(macro)
            }
        }
    }

    private func row(_ macro: Macro) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Circle()
                    .fill(macro.color)
                    .frame(width: 8, height: 8)
                Text(macro.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textStrong)
                Spacer(minLength: 8)
                Text(Double(macro.percent) / 100, format: .percent.precision(.fractionLength(0)))
                    .font(.stat(.subheadline))
                    .foregroundStyle(Theme.textPrimary)
                    .contentTransition(.numericText(value: Double(macro.percent)))
            }
            .lineLimit(1)

            progressBar(macro)

            Text(verbatim: gramsLine(macro))
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }

    /// "112 / 150 g" — whole grams, like the Calendar's averages.
    private func gramsLine(_ macro: Macro) -> String {
        let average = Format.amount(macro.average.rounded())
        guard let goal = macro.goal, goal > 0 else { return Format.grams(macro.average.rounded()) }
        return "\(average) / \(Format.grams(goal.rounded()))"
    }

    @ViewBuilder
    private func progressBar(_ macro: Macro) -> some View {
        if let goal = macro.goal, goal > 0 {
            let fraction = min(1, max(0, macro.average / goal))
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.ringTrack)
                    Capsule()
                        .fill(CalendarRingState(consumed: macro.average, target: goal).color)
                        .frame(width: max(5, fraction * geo.size.width))
                }
            }
            .frame(height: 5)
            .animation(.snappy, value: fraction)
            .accessibilityHidden(true)
        }
    }
}
