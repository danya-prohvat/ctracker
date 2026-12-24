import SwiftUI

/// Weight over the period: the latest weigh-in, the change since the
/// period's first one and a small line chart. The whole card opens the full
/// weight screen (`TrendsRoute.weight`, registered on the tab's stack root).
/// Fewer than two weigh-ins → an invitation instead of an empty chart.
struct TrendsWeightCard: View {
    let points: [TrendsWeightPoint]
    let unitSystem: UnitSystem
    /// Weight goal from the body profile; colours a change that moves toward it.
    let targetKg: Double?
    let start: Date
    let end: Date
    let todayKey: String

    @Environment(\.trendsUnlock) private var unlock
    @Environment(\.locale) private var locale

    var body: some View {
        if unlock != nil {
            // Locked range: `TrendsCard` is the paywall button itself.
            card
        } else {
            NavigationLink(value: TrendsRoute.weight) { card }
                .buttonStyle(.pressableCard)
        }
    }

    private var card: some View {
        TrendsCard(icon: "scalemass.fill", tint: TrendsTint.weight, title: "Weight",
                   trailing: { SettingsRowChevron() }) {
            if let first = points.first, let last = points.last, points.count >= 2 {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .lastTextBaseline, spacing: 12) {
                        latest(last)
                        Spacer(minLength: 8)
                        change(from: first, to: last)
                    }
                    TrendsWeightChart(points: points, unitSystem: unitSystem, start: start, end: end)
                        .frame(height: 112)
                }
            } else if let only = points.first {
                VStack(alignment: .leading, spacing: 10) {
                    latest(only)
                    Text("Add another weigh-in to see how your weight is changing.")
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                }
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Add a weigh-in")
                        .font(.headline)
                        .foregroundStyle(Theme.textPrimary)
                    Text("See how your weight moves along with your calories.")
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
        }
    }

    /// "82.4 kg" big, with the day it was logged underneath.
    private func latest(_ point: TrendsWeightPoint) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(verbatim: amount(point.kg))
                    .font(.stat(.title))
                    .foregroundStyle(Theme.textPrimary)
                    .contentTransition(.numericText(value: point.kg))
                Text(TrendsWeightFormat.unitLabel(unitSystem))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.textTertiary)
            }
            Group {
                if point.dayKey == todayKey {
                    Text("Today")
                } else {
                    Text(point.date, format: .dateTime.day().month(.abbreviated).locale(locale))
                }
            }
            .font(.footnote)
            .foregroundStyle(Theme.textSecondary)
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }

    /// "↓ 0.6 kg · since 17 Dec". Vertical arrows on purpose — they keep
    /// their meaning under RTL. Green when the change moves toward the
    /// weight goal, neutral otherwise; never red.
    private func change(from first: TrendsWeightPoint, to last: TrendsWeightPoint) -> some View {
        let delta = Format.round1(display(last.kg)) - Format.round1(display(first.kg))
        let towardGoal = targetKg.map { abs(last.kg - $0) < abs(first.kg - $0) } ?? false
        let color = towardGoal && delta != 0 ? Theme.accentLabel : Theme.textSecondary
        return VStack(alignment: .trailing, spacing: 1) {
            HStack(spacing: 4) {
                Image(systemName: delta == 0 ? "equal" : (delta < 0 ? "arrow.down" : "arrow.up"))
                    .font(.footnote.weight(.bold))
                Text(verbatim: Format.amount(abs(delta)))
                    .font(.stat(.headline))
                Text(TrendsWeightFormat.unitLabel(unitSystem))
                    .font(.subheadline.weight(.medium))
            }
            .foregroundStyle(color)
            Text("since \(Text(first.date, format: .dateTime.day().month(.abbreviated).locale(locale)))")
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .accessibilityElement(children: .combine)
    }

    private func display(_ kg: Double) -> Double {
        TrendsWeightFormat.display(kg: kg, unitSystem: unitSystem)
    }

    private func amount(_ kg: Double) -> String { Format.amount(display(kg)) }
}
