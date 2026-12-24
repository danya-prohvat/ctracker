import SwiftUI

/// Macro averages of the reported week against the daily goals: the same
/// food-icon tiles and share bars as the Goals page, read-only. Ends with
/// the "protein goal met" line when the week earned one.
struct WeeklyMacrosCard: View {
    let report: WeeklyReport

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            row("Protein", asset: "MacroProtein", tint: Theme.protein,
                average: report.period.averages?.avgProtein, goal: report.proteinGoal)
            SettingsRowDivider()
            row("Fat", asset: "MacroFat", tint: Theme.fat,
                average: report.period.averages?.avgFat, goal: report.fatGoal)
            SettingsRowDivider()
            row("Carbs", asset: "MacroCarbs", tint: Theme.carbs,
                average: report.period.averages?.avgCarbs, goal: report.carbGoal)
            if report.proteinGoalDays > 0 {
                SettingsRowDivider()
                WeeklyHighlightRow(highlight: .proteinGoalMet(days: report.proteinGoalDays))
                    .settingsIconRowPadding()
            }
        }
        .glassCard(cornerRadius: Theme.cornerRadius)
    }

    private func row(_ title: LocalizedStringKey, asset: String, tint: Color,
                     average: Double?, goal: Double?) -> some View {
        let consumed = (average ?? 0).rounded()
        return HStack(spacing: 12) {
            SettingsRowIcon(glyph: .asset(asset), tint: tint)
            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(title)
                        .font(.callout)
                        .foregroundStyle(Theme.textPrimary)
                    Spacer(minLength: 8)
                    value(consumed: consumed, goal: goal)
                        .font(.stat(.subheadline, .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                if let goal, goal > 0 {
                    // Status colour of a retrospective surface, as in Trends
                    // and the calendar's averages; the tile names the macro.
                    MacroShareBar(fraction: consumed / goal,
                                  color: CalendarRingState(consumed: consumed, target: goal).color)
                }
            }
        }
        .settingsIconRowPadding()
        .accessibilityElement(children: .combine)
    }

    /// "146 / 150 g" — the average stands out, the goal recedes. Whole
    /// grams, like the calendar's averages.
    private func value(consumed: Double, goal: Double?) -> Text {
        guard let goal, goal > 0 else {
            return Text(verbatim: Format.grams(consumed)).foregroundStyle(Theme.textPrimary)
        }
        return Text(verbatim: Format.amount(consumed)).foregroundStyle(Theme.textPrimary)
            + Text(verbatim: " / \(Format.grams(goal.rounded()))").foregroundStyle(Theme.textTertiary)
    }
}

#Preview {
    ZStack {
        AppBackground()
        WeeklyMacrosCard(report: .preview)
            .padding(20)
    }
}
