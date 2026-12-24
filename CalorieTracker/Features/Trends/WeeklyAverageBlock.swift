import SwiftUI

/// "AVG CALORIES · 1 850 / 2 300 kcal · 6 of 7 days logged" — the headline
/// numbers of a week, shared by the Today card and the report sheet. The
/// number stays neutral; the day bars next to it carry the status colours.
struct WeeklyAverageBlock: View {
    let report: WeeklyReport

    private var average: Double { report.period.averages?.avgCalories ?? 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Avg calories")
                .font(.footnote)
                .textCase(.uppercase)
                .foregroundStyle(Theme.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(verbatim: Format.kcal(average.rounded()))
                    .font(.stat(.title))
                    .foregroundStyle(Theme.textPrimary)
                    .contentTransition(.numericText(value: average))
                if let budget = report.period.averageBudget {
                    let goal = Format.kcal(budget.rounded())
                    // Its own text, so it stays before the goal in RTL.
                    Text(verbatim: "/")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textTertiary)
                        .accessibilityHidden(true)
                    Text(verbatim: goal)
                        .font(.subheadline)
                        .foregroundStyle(Theme.textTertiary)
                        // Read "of 2 300", not "slash 2 300".
                        .accessibilityLabel(Text("of \(goal)"))
                }
                Text("kcal")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textTertiary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            // A week always has seven days — the literal keeps the plural
            // rule on the first number only.
            Text("\(report.loggedDays) of 7 days logged")
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
        }
    }
}
