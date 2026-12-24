import SwiftUI

/// Line above the chart: the change across the shown weigh-ins with their
/// dates, or — after a tap on the chart — the picked weigh-in. Fixed height,
/// so picking a point never moves the chart.
struct WeightChartCaption: View {
    @Environment(\.locale) private var locale

    let model: WeightChartModel
    let selection: WeightChartPoint?
    let unitSystem: UnitSystem

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            headline
                .font(.stat(.title3))
                .foregroundStyle(Theme.textPrimary)
                .contentTransition(.numericText())
            Text(verbatim: detail)
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(minHeight: 44, alignment: .topLeading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var headline: some View {
        if let point = selection ?? (model.points.count == 1 ? model.points.first : nil) {
            Text(verbatim: WeightFormat.text(display: point.value, unitSystem: unitSystem))
        } else if let delta = model.periodDelta {
            let amount = WeightFormat.text(display: abs(delta), unitSystem: unitSystem)
            if delta == 0 {
                Text(verbatim: amount)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Image(systemName: delta < 0 ? "arrow.down" : "arrow.up")
                        .font(.footnote.weight(.bold))
                    Text(verbatim: amount)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(delta < 0 ? Text("Down \(amount)") : Text("Up \(amount)"))
            }
        } else {
            Text("Forecast")
        }
    }

    /// The picked day, or the span the weigh-ins cover ("26 Nov – 24 Dec").
    private var detail: String {
        if let selection {
            return WeightFormat.rowDate(selection.date, locale: locale)
        }
        guard let first = model.points.first, let last = model.points.last else {
            guard let end = model.forecast.last else { return "" }
            return WeightFormat.shortDate(end.date, locale: locale)
        }
        if first == last { return WeightFormat.rowDate(first.date, locale: locale) }
        return (first.date..<last.date).formatted(
            Date.IntervalFormatStyle(date: .abbreviated, time: .omitted, locale: locale))
    }
}

/// What the three kinds of line mean; only the ones on the chart are listed.
struct WeightChartLegend: View {
    let showsWeight: Bool
    let showsForecast: Bool
    let showsGoal: Bool

    var body: some View {
        HStack(spacing: 14) {
            if showsWeight {
                item("Weight") {
                    Capsule().fill(Theme.accent).frame(width: 14, height: 3)
                }
            }
            if showsForecast {
                item("Forecast") {
                    HStack(spacing: 3) {
                        ForEach(0..<3, id: \.self) { _ in
                            Circle().fill(Theme.accent.opacity(0.75)).frame(width: 3, height: 3)
                        }
                    }
                }
            }
            if showsGoal {
                item("Goal") {
                    HStack(spacing: 2) {
                        ForEach(0..<3, id: \.self) { _ in
                            Rectangle().fill(Theme.textTertiary).frame(width: 4, height: 1.5)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .accessibilityHidden(true)
    }

    private func item(_ title: LocalizedStringKey, @ViewBuilder swatch: () -> some View) -> some View {
        HStack(spacing: 5) {
            swatch()
            Text(title)
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
        }
    }
}
