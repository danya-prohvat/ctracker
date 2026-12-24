import SwiftUI

/// Top card of the weekly report: the headline average, the week's calories
/// day by day against each day's budget, a legend so colour is never the
/// only signal, and the "on target" line when there is one to give.
struct WeeklyCaloriesCard: View {
    let report: WeeklyReport

    private static let states: [CalendarRingState] = [.onTarget, .under, .over]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            WeeklyAverageBlock(report: report)
            WeeklyCaloriesChart(slots: report.slots)
                .frame(height: 168)
            legend
            if report.onTargetDays > 0 {
                Rectangle()
                    .fill(Theme.separator)
                    .frame(height: 1)
                WeeklyHighlightRow(highlight: .caloriesOnTarget(days: report.onTargetDays))
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 18)
    }

    /// Wraps to a second line in long languages instead of truncating.
    private var legend: some View {
        FlowLayout(spacing: 12) {
            if report.period.averageBudget != nil {
                legendItem(Text("daily goal")) {
                    Capsule()
                        .fill(Theme.textSecondary)
                        .frame(width: 12, height: 2)
                }
            }
            ForEach(Array(Self.states.enumerated()), id: \.offset) { _, state in
                // Already-localized word from the shared state type.
                legendItem(Text(state.name)) {
                    Circle()
                        .fill(state.color)
                        .frame(width: 8, height: 8)
                }
            }
        }
        .font(.caption)
    }

    private func legendItem(_ label: Text, @ViewBuilder mark: () -> some View) -> some View {
        HStack(spacing: 4) {
            mark()
            label.foregroundStyle(Theme.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    ZStack {
        AppBackground()
        WeeklyCaloriesCard(report: .preview)
            .padding(20)
    }
}
