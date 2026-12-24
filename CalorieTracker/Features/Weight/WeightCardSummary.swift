import SwiftUI

/// Text block of the Today weight card, one of its states:
/// nothing known → a quiet invitation; a weight (a weigh-in, or only the
/// profile weight from onboarding) → the number, the change since the first
/// weigh-in, and one line about the goal or what to do next.
struct WeightCardSummary: View {
    @Environment(\.locale) private var locale

    let progress: WeightProgress?
    let unitSystem: UnitSystem

    var body: some View {
        if let progress {
            known(progress)
        } else {
            invitation
        }
    }

    private var invitation: some View {
        HStack(spacing: 12) {
            Image(systemName: "scalemass.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.accentIcon)
                .frame(width: 36, height: 36)
                .background(Theme.accentSoftAlt, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Track your weight")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text("Log it in a few taps")
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
            }
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func known(_ progress: WeightProgress) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(verbatim: WeightFormat.number(progress.currentKg, unitSystem: unitSystem))
                    .font(.stat(.title2))
                    .foregroundStyle(Theme.textPrimary)
                    .contentTransition(.numericText(value: progress.currentKg))
                Text(verbatim: WeightFormat.unit(unitSystem))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
                if let delta = shownDelta(progress) {
                    WeightChangeBadge(delta: delta, unitSystem: unitSystem,
                                      isProgress: progress.changeIsProgress)
                        .padding(.leading, 3)
                }
            }
            .lineLimit(1)
            detail(progress)
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .animation(.snappy, value: progress.currentKg)
    }

    /// Change since the first weigh-in in the user's units; nil while there
    /// is nothing to compare or the two numbers read the same.
    private func shownDelta(_ progress: WeightProgress) -> Double? {
        guard progress.changeKg != nil else { return nil }
        let delta = WeightFormat.delta(from: progress.startKg, to: progress.currentKg,
                                       unitSystem: unitSystem)
        return delta == 0 ? nil : delta
    }

    @ViewBuilder
    private func detail(_ progress: WeightProgress) -> some View {
        if let goal = progress.goal {
            let target = WeightFormat.text(goal.targetKg, unitSystem: unitSystem)
            if goal.isReached {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(Theme.accent)
                        .accessibilityHidden(true)
                    Text("Goal \(target) reached")
                }
            } else if let date = goal.date {
                Text("Goal \(target) · \(WeightFormat.shortDate(date, locale: locale))")
            } else {
                Text("Goal \(target)")
            }
        } else if !progress.hasWeighIns {
            Text("Log today's weight to start your chart")
        } else if shownDelta(progress) != nil, let start = progress.startDayKey.flatMap(DayKey.date(from:)) {
            Text("since \(WeightFormat.shortDate(start, locale: locale))")
        } else {
            Text("Log daily to see your trend")
        }
    }
}

#Preview {
    ZStack {
        AppBackground()
        VStack(alignment: .leading, spacing: 16) {
            WeightCardSummary(progress: nil, unitSystem: .metric)
            WeightCardSummary(
                progress: WeightProgress(currentKg: 82.4, hasWeighIns: true, latestDayKey: DayKey.today,
                                         startKg: 86.9, startDayKey: "2026-09-24", changeKg: -4.5, goal: nil),
                unitSystem: .metric
            )
        }
        .padding(20)
        .glassCard()
        .padding(20)
    }
}
