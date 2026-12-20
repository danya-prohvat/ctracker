import SwiftUI
import Charts

/// Weight forecast of the plan screen (Stage 3): the weekly points from
/// `GoalCalculator.weightForecast` as a line over a soft green area, start /
/// end labels under the chart and, when an occasion was chosen, a marker at
/// the goal date. Values are shown in the user's units; axes stay quiet.
struct WeightForecastChart: View {
    let points: [WeightForecastPoint]
    let useImperial: Bool
    let event: OnboardingEvent?

    @Environment(\.locale) private var locale

    private func shown(_ kg: Double) -> Double {
        useImperial ? BodyUnits.lbs(fromKg: kg) : kg
    }

    /// Domain with a little air above and below the curve.
    private var yDomain: ClosedRange<Double> {
        let values = points.map { shown($0.weightKg) }
        let low = values.min() ?? 0, high = values.max() ?? 1
        let pad = max(1, (high - low) * 0.25)
        return (low - pad)...(high + pad)
    }

    private var showsEvent: Bool {
        guard let event else { return false }
        return event != .justForMe
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Chart {
                ForEach(points) { point in
                    AreaMark(
                        x: .value("Date", point.date),
                        yStart: .value("Floor", yDomain.lowerBound),
                        yEnd: .value("Weight", shown(point.weightKg))
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Theme.accent.opacity(0.35), Theme.accent.opacity(0.03)],
                            startPoint: .top, endPoint: .bottom
                        )
                    )
                    .interpolationMethod(.catmullRom)
                    LineMark(
                        x: .value("Date", point.date),
                        y: .value("Weight", shown(point.weightKg))
                    )
                    .foregroundStyle(Theme.accent)
                    .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                    .interpolationMethod(.catmullRom)
                }
                if let last = points.last {
                    PointMark(
                        x: .value("Date", last.date),
                        y: .value("Weight", shown(last.weightKg))
                    )
                    .foregroundStyle(Theme.accent)
                    .symbolSize(70)
                    .annotation(position: .top, alignment: .trailing, spacing: 8) {
                        if showsEvent, let event {
                            eventLabel(event)
                        }
                    }
                }
            }
            .chartYScale(domain: yDomain)
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                    AxisValueLabel {
                        if let number = value.as(Double.self) {
                            Text(verbatim: Format.amount(number.rounded()))
                                .font(.caption2)
                                .foregroundStyle(Theme.textTertiary)
                        }
                    }
                }
            }
            .frame(height: 180)

            if let first = points.first, let last = points.last {
                HStack(alignment: .top) {
                    Text("Today · \(weightText(first.weightKg))")
                    Spacer(minLength: 12)
                    Text("\(GoalDateFormat.string(last.date, locale: locale)) · \(weightText(last.weightKg))")
                        .multilineTextAlignment(.trailing)
                }
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
            }
        }
    }

    private func eventLabel(_ event: OnboardingEvent) -> some View {
        HStack(spacing: 4) {
            Image(systemName: event.icon)
            Text(event.label)
        }
        .font(.caption2.weight(.semibold))
        .foregroundStyle(Theme.accentDeep)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Theme.accentSoft, in: Capsule())
    }

    private func weightText(_ kg: Double) -> String {
        if useImperial {
            return String(localized: "\(Format.amount(BodyUnits.lbs(fromKg: kg).rounded())) lbs", bundle: AppLanguage.current)
        }
        return String(localized: "\(Format.amount(kg.rounded())) kg", bundle: AppLanguage.current)
    }
}

#Preview {
    let today = Date()
    let goal = Calendar.current.date(byAdding: .day, value: 84, to: today) ?? today
    let points = GoalForecast.points(currentKg: 72, targetKg: 65, goalDate: goal,
                                     from: today, calendar: .current)
    return ZStack {
        AppBackground()
        WeightForecastChart(points: points, useImperial: false, event: .vacation)
            .padding(16)
            .glassCard(cornerRadius: 20)
            .padding(20)
    }
}
