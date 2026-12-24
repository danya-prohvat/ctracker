import SwiftUI

/// The goal of the plan on the progress screen: "Reach 76 kg by 14 March",
/// the pace it assumes, and a bar from the first weigh-in to the target.
/// The date is the recomputed one (`WeightProgress`), so the card says so.
struct WeightGoalCard: View {
    @Environment(\.locale) private var locale

    let progress: WeightProgress
    let goal: WeightGoalProgress
    let unitSystem: UnitSystem

    private var target: String { WeightFormat.text(goal.targetKg, unitSystem: unitSystem) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                SettingsRowIcon(systemName: goal.isReached ? "checkmark.seal.fill" : "flag.checkered",
                                tint: Theme.tileGreen)
                VStack(alignment: .leading, spacing: 3) {
                    title
                        .font(.headline)
                        .foregroundStyle(Theme.textPrimary)
                    subtitle
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer(minLength: 0)
            }
            if let fraction = goal.fraction { way(fraction) }
        }
        .padding(18)
        .glassCard()
        .accessibilityElement(children: .combine)
    }

    private var title: Text {
        if goal.isReached { return Text("Goal reached") }
        if let date = goal.date {
            return Text("Reach \(target) by \(GoalDateFormat.string(date, locale: locale))")
        }
        return Text("Goal \(target)")
    }

    private var subtitle: Text {
        if goal.isReached { return Text("You reached \(target)") }
        guard goal.date != nil, let pace = goal.weeklyPaceKg else {
            return Text("Log your weight to see how close you are")
        }
        let shown = unitSystem == .us ? BodyUnits.lbs(fromKg: pace) : pace
        let paceText = WeightFormat.text(display: Format.round1(shown), unitSystem: unitSystem)
        return Text("At \(paceText) per week from today. The date updates with every weigh-in.")
    }

    /// Bar from the first weigh-in to the target with both ends labelled.
    private func way(_ fraction: Double) -> some View {
        VStack(spacing: 7) {
            bar(fraction)
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: WeightFormat.text(progress.startKg, unitSystem: unitSystem))
                Spacer(minLength: 8)
                Text("\(Int((fraction * 100).rounded()))% of the way")
                    .foregroundStyle(Theme.accentLabel)
                Spacer(minLength: 8)
                Text(verbatim: target)
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(Theme.textSecondary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
    }

    private func bar(_ fraction: Double) -> some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.barTrack)
                Capsule()
                    .fill(Theme.accent)
                    .frame(width: max(geometry.size.width * fraction, fraction > 0 ? 8 : 0))
            }
        }
        .frame(height: 8)
        .animation(.spring(duration: 0.6), value: fraction)
        .accessibilityHidden(true)
    }
}
