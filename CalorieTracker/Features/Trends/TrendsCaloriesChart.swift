import SwiftUI
import Charts

/// Calories per day (per week on the 90-day range) against the budget.
/// Each bar stands on a pale track as tall as that day's budget — the app's
/// ring language turned into a column: track = goal, fill = eaten. The fill
/// takes the day's `CalendarRingState` colour (neutral / green / amber,
/// never red); an unlogged day has neither track nor bar, so it reads as a
/// gap, not as a zero.
///
/// Time runs leading → trailing: Swift Charts mirrors the plot under RTL,
/// so in Arabic the newest day sits on the left, like the calendar grid.
struct TrendsCaloriesChart: View {
    let bars: [TrendsBar]
    let range: TrendsRange
    /// Period bounds: local midnight of the first day … midnight after the last.
    let start: Date
    let end: Date

    @Environment(\.locale) private var locale
    /// Bars rise from the baseline on first appearance (spring, like the rings).
    @State private var grown = false

    var body: some View {
        Chart(bars) { bar in
            let span = TrendsChartAxis.inset(bar, range: range)
            if let budget = bar.budget {
                RectangleMark(xStart: .value(TrendsPlotAnchor.start, span.lowerBound), xEnd: .value(TrendsPlotAnchor.end, span.upperBound),
                              yStart: .value(TrendsPlotAnchor.base, 0), yEnd: .value("Goal", budget))
                    .foregroundStyle(Theme.ringTrack)
                    .clipShape(barShape)
                    .accessibilityHidden(true)
            }
            RectangleMark(xStart: .value(TrendsPlotAnchor.start, span.lowerBound), xEnd: .value(TrendsPlotAnchor.end, span.upperBound),
                          yStart: .value(TrendsPlotAnchor.base, 0), yEnd: .value("Calories", grown ? bar.calories : 0))
                .foregroundStyle(bar.state.color)
                .clipShape(barShape)
                .accessibilityLabel(Text(bar.start, format: .dateTime.day().month().locale(locale)))
                .accessibilityValue(Text("\(Format.kcal(bar.calories.rounded())) kcal"))
        }
        .chartXScale(domain: start...end)
        .chartYScale(domain: 0...scale.top)
        .chartXAxis { xAxis }
        .chartYAxis {
            AxisMarks(position: .trailing, values: scale.ticks) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 1))
                    .foregroundStyle(Theme.separator)
                AxisValueLabel {
                    if let kcal = value.as(Double.self), kcal > 0 {
                        Text(verbatim: Format.kcal(kcal))
                            .font(.caption2)
                            .foregroundStyle(Theme.textTertiary)
                    }
                }
            }
        }
        .chartLegend(.hidden)
        .onAppear {
            withAnimation(.spring(duration: 0.7, bounce: 0.18)) { grown = true }
        }
    }

    private var scale: (top: Double, ticks: [Double]) {
        TrendsChartAxis.yScale(peak: bars.map { max($0.calories, $0.budget ?? 0) }.max() ?? 0)
    }

    /// Rounded top, square foot — the bar stands on the baseline.
    private var barShape: UnevenRoundedRectangle {
        let radius: CGFloat = range == .month ? 2.5 : 5
        return UnevenRoundedRectangle(topLeadingRadius: radius, topTrailingRadius: radius,
                                      style: .continuous)
    }

    @AxisContentBuilder
    private var xAxis: some AxisContent {
        switch range {
        case .week:
            // A weekday letter under every day, logged or not.
            AxisMarks(values: TrendsChartAxis.dayMiddles(from: start, to: end)) { value in
                AxisValueLabel {
                    if let date = value.as(Date.self) {
                        Text(date, format: .dateTime.weekday(.narrow).locale(locale))
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(Theme.textTertiary)
                    }
                }
            }
        case .month:
            AxisMarks(values: TrendsChartAxis.weekStarts(from: start, to: end)) { value in
                // Health-style tick: a faint line between two days.
                AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                    .foregroundStyle(Theme.separator)
                dateLabel(value, format: .dateTime.day().month(.abbreviated).locale(locale))
            }
        case .quarter:
            // Months start mid-week, so a line would cut through a bar.
            AxisMarks(values: TrendsChartAxis.monthStarts(from: start, to: end)) { value in
                dateLabel(value, format: .dateTime.month(.abbreviated).locale(locale))
            }
        }
    }

    private func dateLabel(_ value: AxisValue, format: Date.FormatStyle) -> some AxisMark {
        AxisValueLabel {
            if let date = value.as(Date.self) {
                Text(date, format: format)
                    .font(.caption2)
                    .foregroundStyle(Theme.textTertiary)
            }
        }
    }
}
