import SwiftUI
import Charts

/// The weight chart (Swift Charts): real weigh-ins as a solid green line
/// over a soft fill, the forecast to the goal date as a dotted continuation
/// ending in a hollow marker, the goal as a dashed gray rule. A tap picks the
/// nearest weigh-in (a tap never competes with the page scroll — no drag
/// selection on purpose). The line draws in once, on first appearance.
struct WeightChart: View {
    @Environment(\.locale) private var locale

    let model: WeightChartModel
    /// "Goal 76 kg", drawn on the goal rule.
    var goalLabel: String?
    @Binding var selection: WeightChartPoint?
    var isInteractive = true

    @State private var revealed = false

    /// Series names only keep the two lines apart — never shown or spoken.
    private static let series = "series"

    var body: some View {
        Chart {
            goalRule
            historyMarks
            forecastMarks
            pointMarks
            goalCaption
            selectionMarks
        }
        .chartXScale(domain: model.xDomain)
        .chartYScale(domain: model.yDomain)
        .chartXAxis { xAxis }
        .chartYAxis { yAxis }
        .chartLegend(.hidden)
        .chartOverlay { proxy in tapLayer(proxy) }
        .mask(alignment: .leading) {
            // Wider than the chart: axis labels on the edges overhang it.
            GeometryReader { geometry in
                Rectangle()
                    .frame(width: revealed ? geometry.size.width + 32 : 0)
                    .padding(.vertical, -16)
                    .offset(x: -16)
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
        .onAppear {
            withAnimation(.easeOut(duration: 0.7)) { revealed = true }
        }
    }

    // MARK: - Marks

    @ChartContentBuilder
    private var goalRule: some ChartContent {
        if let goal = model.goalValue {
            RuleMark(y: .value("Goal", goal))
                .foregroundStyle(Theme.textTertiary)
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
        }
    }

    /// The label rides an invisible twin of the rule that is drawn after
    /// the lines: a weight line that crosses the goal passes behind it.
    @ChartContentBuilder
    private var goalCaption: some ChartContent {
        if let goal = model.goalValue, let goalLabel {
            RuleMark(y: .value("Goal", goal))
                .foregroundStyle(.clear)
                .accessibilityHidden(true)
                .annotation(position: model.goalIsBelow ? .top : .bottom, alignment: .leading, spacing: 4) {
                    WeightChartGoalLabel(text: goalLabel)
                }
        }
    }

    @ChartContentBuilder
    private var historyMarks: some ChartContent {
        ForEach(model.points) { point in
            AreaMark(x: .value("Date", point.date),
                     yStart: .value("Weight", model.yDomain.lowerBound),
                     yEnd: .value("Weight", point.value))
                .foregroundStyle(LinearGradient(
                    colors: [Theme.accent.opacity(0.24), Theme.accent.opacity(0.02)],
                    startPoint: .top, endPoint: .bottom))
                .interpolationMethod(.monotone)
                .accessibilityHidden(true)
        }
        ForEach(model.points) { point in
            LineMark(x: .value("Date", point.date), y: .value("Weight", point.value),
                     series: .value(Self.series, "weight"))
                .foregroundStyle(Theme.accent)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                .interpolationMethod(.monotone)
        }
    }

    @ChartContentBuilder
    private var forecastMarks: some ChartContent {
        ForEach(model.forecast) { point in
            LineMark(x: .value("Date", point.date), y: .value("Weight", point.value),
                     series: .value(Self.series, "forecast"))
                .foregroundStyle(Theme.accent.opacity(0.75))
                .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, dash: [0.5, 6]))
        }
        if let goal = model.goalPoint {
            PointMark(x: .value("Date", goal.date), y: .value("Weight", goal.value))
                .symbol { dot(diameter: 11, fill: Theme.card, ring: Theme.accent) }
        }
    }

    @ChartContentBuilder
    private var pointMarks: some ChartContent {
        if let diameter = model.pointDiameter {
            ForEach(model.points) { point in
                PointMark(x: .value("Date", point.date), y: .value("Weight", point.value))
                    .symbol { dot(diameter: diameter, fill: Theme.accent, ring: Theme.card) }
            }
        }
        if let last = model.points.last {
            PointMark(x: .value("Date", last.date), y: .value("Weight", last.value))
                .symbol { dot(diameter: 12, fill: Theme.accent, ring: Theme.card) }
        }
    }

    @ChartContentBuilder
    private var selectionMarks: some ChartContent {
        if let selection {
            RuleMark(x: .value("Date", selection.date))
                .foregroundStyle(Theme.textTertiary)
                .lineStyle(StrokeStyle(lineWidth: 1))
            PointMark(x: .value("Date", selection.date), y: .value("Weight", selection.value))
                .symbol { dot(diameter: 14, fill: Theme.card, ring: Theme.accent) }
        }
    }

    private func dot(diameter: CGFloat, fill: Color, ring: Color) -> some View {
        WeightChartDot(diameter: diameter, fill: fill, ring: ring)
    }

    // MARK: - Axes

    /// Day and month; month and year once the span passes about ten months.
    private var dateStyle: Date.FormatStyle {
        let span = model.xDomain.upperBound.timeIntervalSince(model.xDomain.lowerBound)
        let style: Date.FormatStyle = span > 300 * 86_400
            ? .dateTime.month(.abbreviated).year(.twoDigits)
            : .dateTime.day().month(.abbreviated)
        return style.locale(locale)
    }

    private var xAxis: some AxisContent {
        AxisMarks(preset: .aligned, values: .automatic(desiredCount: 4)) { value in
            AxisGridLine().foregroundStyle(Theme.separator)
            AxisValueLabel {
                if let date = value.as(Date.self) {
                    axisLabel(date.formatted(dateStyle))
                }
            }
        }
    }

    private var yAxis: some AxisContent {
        AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { value in
            AxisGridLine().foregroundStyle(Theme.separator)
            AxisValueLabel {
                if let weight = value.as(Double.self) {
                    axisLabel(Format.amount(weight))
                }
            }
        }
    }

    private func axisLabel(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.caption2)
            .foregroundStyle(Theme.textTertiary)
    }

    // MARK: - Selection

    private func tapLayer(_ proxy: ChartProxy) -> some View {
        GeometryReader { geometry in
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { location in
                    guard isInteractive, let frame = proxy.plotFrame else { return }
                    let x = location.x - geometry[frame].origin.x
                    guard let date = proxy.value(atX: x, as: Date.self),
                          let nearest = model.point(nearest: date) else { return }
                    withAnimation(.snappy(duration: 0.2)) {
                        selection = nearest == selection ? nil : nearest
                    }
                }
        }
    }
}
