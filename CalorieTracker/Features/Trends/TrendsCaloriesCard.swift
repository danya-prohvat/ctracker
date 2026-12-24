import SwiftUI

/// Hero card of the Trends tab: the average calories per logged day against
/// the average budget, a verdict chip, the bar chart and a legend that
/// counts the days by state. Colours follow `CalendarRingState` — neutral,
/// green, amber; never red.
struct TrendsCaloriesCard: View {
    let snapshot: TrendsSnapshot
    /// The user's plain calorie goal — tells an activity bonus in the budget.
    let calorieGoal: Double?

    private var period: TrendsPeriod { snapshot.period }
    private var average: Double { (period.averages?.avgCalories ?? 0).rounded() }
    private var state: CalendarRingState {
        CalendarRingState(consumed: average, target: period.averageBudget)
    }

    var body: some View {
        TrendsCard(icon: "flame.fill", tint: TrendsTint.calories, title: "Calories",
                   trailing: { loggedNote }) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(verbatim: Format.kcal(average))
                        .font(.stat(.largeTitle))
                        .foregroundStyle(Theme.textPrimary)
                        .contentTransition(.numericText(value: average))
                    Text("kcal")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Theme.textTertiary)
                    Spacer(minLength: 8)
                    if period.averageBudget != nil { verdictChip }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)

                subline
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.top, 1)

                TrendsCaloriesChart(bars: snapshot.bars, range: snapshot.range,
                                    start: snapshot.chartStart, end: period.endDate)
                    .frame(height: 176)
                    .padding(.top, 18)
                    // A new range is a new chart: crossfade, and let the
                    // bars rise again instead of morphing 7 into 30.
                    .id(snapshot.range)
                    .transition(.opacity)

                TrendsCaloriesLegend(counts: period.stateCounts,
                                     showsGoal: period.averageBudget != nil,
                                     weekly: snapshot.range.bucketDays > 1,
                                     includesActivity: period.averageBonus(goal: calorieGoal) >= 1)
                    .padding(.top, 14)
            }
        }
    }

    private var loggedNote: some View {
        Text("\(period.days.count) of \(period.dayCount) days logged")
            .font(.caption)
            .foregroundStyle(Theme.textTertiary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    @ViewBuilder
    private var subline: some View {
        if let budget = period.averageBudget {
            Text("Avg per day · goal \(Format.kcal(budget.rounded())) kcal")
        } else {
            Text("Avg per day")
        }
    }

    /// "on target" / "under" / "over" for the period's average — the same
    /// words and hues as the calendar legend, as a soft capsule.
    private var verdictChip: some View {
        let style: (text: Color, fill: Color) = switch state {
        case .onTarget: (Theme.accentDeep, Theme.accentSoft)
        case .under: (Theme.textSecondary, Theme.controlFill)
        case .over: (Theme.warning, Theme.warningSoft)
        }
        return Text(state.name)
            .font(.caption.weight(.semibold))
            .foregroundStyle(style.text)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(style.fill, in: Capsule())
            .badgeFit()
    }
}

/// Legend under the calories chart: how many logged days ended in each
/// state, what the pale track means, and the two fine-print notes.
struct TrendsCaloriesLegend: View {
    let counts: TrendsStateCounts
    let showsGoal: Bool
    let weekly: Bool
    let includesActivity: Bool

    private static let states: [CalendarRingState] = [.onTarget, .under, .over]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Without a goal there is nothing to judge the days by.
            if showsGoal {
                FlowLayout(spacing: 14) {
                    ForEach(Self.states.filter { counts[$0] > 0 }, id: \.self) { state in
                        item(swatch: Circle().fill(state.color).frame(width: 8, height: 8),
                             count: counts[state], label: Text(state.name))
                    }
                    item(swatch: RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(Theme.ringTrack).frame(width: 8, height: 12),
                         count: nil, label: Text("Goal"))
                }
            }
            if weekly || includesActivity {
                notes
                    .font(.caption2)
                    .foregroundStyle(Theme.textTertiary)
            }
        }
        .font(.caption)
    }

    private func item(swatch: some View, count: Int?, label: Text) -> some View {
        HStack(spacing: 5) {
            swatch
            if let count {
                Text(verbatim: Format.amount(Double(count)))
                    .font(.stat(.caption))
                    .foregroundStyle(Theme.textPrimary)
            }
            label.foregroundStyle(Theme.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var notes: some View {
        VStack(alignment: .leading, spacing: 2) {
            if weekly { Text("Bars are weekly averages.") }
            if includesActivity { Text("The goal includes activity calories.") }
        }
    }
}
