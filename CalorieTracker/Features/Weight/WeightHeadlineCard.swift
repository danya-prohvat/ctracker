import SwiftUI

/// Top card of the progress screen: the current weight, big, with the "Log"
/// button, then two numbers under a hairline — the change since the first
/// weigh-in and what is left to the goal (or the starting weight when the
/// plan has no target).
struct WeightHeadlineCard: View {
    @Environment(\.locale) private var locale

    let progress: WeightProgress
    let unitSystem: UnitSystem
    let todayKey: String
    let onLog: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Current weight")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.textSecondary)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(verbatim: WeightFormat.number(progress.currentKg, unitSystem: unitSystem))
                            .font(.stat(.largeTitle))
                            .foregroundStyle(Theme.textPrimary)
                            .contentTransition(.numericText(value: progress.currentKg))
                        Text(verbatim: WeightFormat.unit(unitSystem))
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    status
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer(minLength: 8)
                logButton
            }
            Rectangle()
                .fill(Theme.separator)
                .frame(height: 1)
            if progress.hasWeighIns {
                HStack(alignment: .top, spacing: 12) {
                    changeColumn
                    secondColumn
                }
            } else {
                // Onboarded before 1.1: the plan's weight is the start, the
                // first real weigh-in is still to come.
                Label("Log today's weight to start your chart", systemImage: "chart.xyaxis.line")
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .padding(22)
        .glassCard()
        .animation(.snappy, value: progress.currentKg)
    }

    @ViewBuilder
    private var status: some View {
        if !progress.hasWeighIns {
            Text("From your plan")
        } else if progress.latestDayKey == todayKey {
            Text("Logged today")
        } else if let day = progress.latestDayKey.flatMap(DayKey.date(from:)) {
            Text("Last weigh-in · \(WeightFormat.shortDate(day, locale: locale))")
        }
    }

    private var logButton: some View {
        Button(action: onLog) {
            HStack(spacing: 5) {
                Image(systemName: "plus")
                    .font(.subheadline.weight(.bold))
                Text("Log")
                    .font(.body.weight(.semibold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .frame(height: 44)
            .background(Theme.accentStrong, in: Capsule())
            .badgeFit()
        }
        .buttonStyle(.pressableScale)
        .accessibilityLabel("Log weight")
    }

    // MARK: - Columns

    private var changeColumn: some View {
        let delta = progress.changeKg == nil ? nil
            : WeightFormat.delta(from: progress.startKg, to: progress.currentKg, unitSystem: unitSystem)
        return column(title: "Change", caption: changeCaption) {
            if let delta, delta != 0 {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Image(systemName: delta < 0 ? "arrow.down" : "arrow.up")
                        .font(.subheadline.weight(.bold))
                    Text(verbatim: WeightFormat.text(display: abs(delta), unitSystem: unitSystem))
                }
                .foregroundStyle(progress.changeIsProgress ? Theme.accent : Theme.textPrimary)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(delta < 0
                    ? Text("Down \(WeightFormat.text(display: abs(delta), unitSystem: unitSystem))")
                    : Text("Up \(WeightFormat.text(display: abs(delta), unitSystem: unitSystem))"))
            } else {
                Text(verbatim: "—")
                    .font(.stat(.title2, .regular))
                    .foregroundStyle(Theme.textTertiary)
            }
        }
    }

    private var changeCaption: Text {
        guard progress.changeKg != nil,
              let start = progress.startDayKey.flatMap(DayKey.date(from:)) else {
            return Text("After your next weigh-in")
        }
        return Text("since \(WeightFormat.shortDate(start, locale: locale))")
    }

    @ViewBuilder
    private var secondColumn: some View {
        if let goal = progress.goal {
            let target = WeightFormat.text(goal.targetKg, unitSystem: unitSystem)
            if goal.isReached {
                column(title: "Goal", caption: Text("Goal reached")) {
                    Text(verbatim: target).foregroundStyle(Theme.accent)
                }
            } else {
                let left = abs(WeightFormat.delta(from: progress.currentKg, to: goal.targetKg,
                                                  unitSystem: unitSystem))
                column(title: "To goal", caption: Text("Goal \(target)")) {
                    Text(verbatim: WeightFormat.text(display: left, unitSystem: unitSystem))
                        .foregroundStyle(Theme.textPrimary)
                }
            }
        } else {
            column(title: "Start", caption: progress.startDayKey.flatMap(DayKey.date(from:)).map {
                Text(verbatim: WeightFormat.shortDate($0, locale: locale))
            }) {
                Text(verbatim: WeightFormat.text(progress.startKg, unitSystem: unitSystem))
                    .foregroundStyle(Theme.textPrimary)
            }
        }
    }

    private func column(title: LocalizedStringKey, caption: Text?,
                        @ViewBuilder value: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.footnote)
                .textCase(.uppercase)
                .foregroundStyle(Theme.textSecondary)
            value()
                .font(.stat(.title2))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.numericText())
            if let caption {
                caption
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
