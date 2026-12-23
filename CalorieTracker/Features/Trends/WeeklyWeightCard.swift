import SwiftUI

/// Weight row of the weekly report — shown only when the week has a
/// weigh-in: the week's last weight and how far it moved. The direction is
/// an up / down arrow, never a signed number (a leading minus wanders to
/// the wrong side under RTL) and never a colour: whether down is good
/// depends on the user's goal.
struct WeeklyWeightCard: View {
    let weight: WeeklyWeightChange
    let unitSystem: UnitSystem

    var body: some View {
        HStack(spacing: 12) {
            SettingsRowIcon(systemName: "scalemass.fill", tint: Theme.tileSlate)
            VStack(alignment: .leading, spacing: 2) {
                amount(inUserUnit(weight.latestKg))
                    .font(.stat(.callout, .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text("Last weigh-in of the week")
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
            }
            Spacer(minLength: 12)
            if let delta = weight.delta(unitSystem: unitSystem) {
                if delta == 0 {
                    Text("No change")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.trailing)
                } else {
                    HStack(spacing: 4) {
                        Image(systemName: delta < 0 ? "arrow.down" : "arrow.up")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(Theme.textSecondary)
                            .accessibilityLabel(delta < 0 ? Text("Decrease") : Text("Increase"))
                        amount(abs(delta))
                            .font(.stat(.title3))
                            .foregroundStyle(Theme.textPrimary)
                            .multilineTextAlignment(.trailing)
                    }
                }
            }
        }
        .settingsIconRowPadding()
        .glassCard(cornerRadius: Theme.cornerRadius)
        .accessibilityElement(children: .combine)
    }

    private func inUserUnit(_ kg: Double) -> Double {
        unitSystem == .us ? BodyUnits.lbs(fromKg: kg) : kg
    }

    /// `value` is already in the user's unit.
    private func amount(_ value: Double) -> Text {
        unitSystem == .us ? Text("\(Format.amount(value)) lbs") : Text("\(Format.amount(value)) kg")
    }
}

#Preview {
    ZStack {
        AppBackground()
        VStack(spacing: 12) {
            WeeklyWeightCard(weight: WeeklyWeightChange(latestKg: 82.7, baselineKg: 83.1), unitSystem: .metric)
            WeeklyWeightCard(weight: WeeklyWeightChange(latestKg: 82.7, baselineKg: 81.9), unitSystem: .us)
            WeeklyWeightCard(weight: WeeklyWeightChange(latestKg: 82.7, baselineKg: 82.7), unitSystem: .metric)
            WeeklyWeightCard(weight: WeeklyWeightChange(latestKg: 82.7, baselineKg: nil), unitSystem: .metric)
        }
        .padding(20)
    }
}
