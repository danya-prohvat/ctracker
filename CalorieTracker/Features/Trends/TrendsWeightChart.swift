import SwiftUI
import Charts

/// Small weight line for the Trends weight card: a smooth line over a soft
/// fade, every weigh-in a dot while there are few of them, the latest one
/// always marked. No axes — the card states the numbers; the first and last
/// dates sit under the plot. The y range hugs the data, so a change of a
/// few hundred grams is still a visible slope. Mirrors under RTL like the
/// calories chart (newest on the left).
struct TrendsWeightChart: View {
    let points: [TrendsWeightPoint]
    let unitSystem: UnitSystem
    /// Period bounds, so a weigh-in sits where its day is in the range.
    let start: Date
    let end: Date

    @Environment(\.locale) private var locale

    private var tint: Color { TrendsTint.weight }

    private func value(_ point: TrendsWeightPoint) -> Double {
        TrendsWeightFormat.display(kg: point.kg, unitSystem: unitSystem)
    }

    /// Noon of the weigh-in's day: centred in its day slot, so today's dot
    /// keeps clear of the plot's edge.
    private func moment(_ point: TrendsWeightPoint) -> Date {
        point.date.addingTimeInterval(12 * 3600)
    }

    /// Data range padded by a quarter of its spread (at least 0.4 of a unit).
    private var domain: ClosedRange<Double> {
        let values = points.map(value)
        let low = values.min() ?? 0, high = values.max() ?? 1
        let pad = max(0.4, (high - low) * 0.25)
        return (low - pad)...(high + pad)
    }

    var body: some View {
        VStack(spacing: 6) {
            Chart {
                ForEach(points) { point in
                    AreaMark(x: .value("Day", moment(point)),
                             yStart: .value(TrendsPlotAnchor.floor, domain.lowerBound),
                             yEnd: .value("Weight", value(point)))
                        .interpolationMethod(.monotone)
                        .foregroundStyle(LinearGradient(
                            colors: [tint.opacity(0.26), tint.opacity(0)],
                            startPoint: .top, endPoint: .bottom
                        ))
                        .accessibilityHidden(true)
                    LineMark(x: .value("Day", moment(point)), y: .value("Weight", value(point)))
                        .interpolationMethod(.monotone)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                        .foregroundStyle(tint)
                        .accessibilityLabel(Text(point.date, format: .dateTime.day().month().locale(locale)))
                        .accessibilityValue(Text(verbatim: Format.amount(value(point))))
                }
                if points.count <= 12 {
                    ForEach(points.dropLast()) { point in
                        dot(point, size: 6)
                    }
                }
                if let last = points.last {
                    dot(last, size: 10)
                }
            }
            .chartXScale(domain: start...end)
            .chartYScale(domain: domain)
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .chartLegend(.hidden)

            HStack {
                Text(start, format: .dateTime.day().month(.abbreviated).locale(locale))
                Spacer()
                // `end` is the midnight after the last day.
                Text(end.addingTimeInterval(-1), format: .dateTime.day().month(.abbreviated).locale(locale))
            }
            .font(.caption2)
            .foregroundStyle(Theme.textTertiary)
            .accessibilityHidden(true)
        }
    }

    /// A weigh-in dot: tinted core on a card-coloured ring, so it reads on
    /// top of the line and the fade (the weight screen's chart does the same).
    private func dot(_ point: TrendsWeightPoint, size: CGFloat) -> some ChartContent {
        PointMark(x: .value("Day", moment(point)), y: .value("Weight", value(point)))
            .symbol {
                Circle()
                    .fill(tint)
                    .frame(width: size, height: size)
                    .padding(2)
                    .background(Theme.card, in: Circle())
            }
            .accessibilityHidden(true)
    }
}

/// Weight in the user's units: kg for Metric, lbs for US. Storage is always kg.
enum TrendsWeightFormat {
    static func display(kg: Double, unitSystem: UnitSystem) -> Double {
        unitSystem == .us ? BodyUnits.lbs(fromKg: kg) : kg
    }

    static func unitLabel(_ unitSystem: UnitSystem) -> LocalizedStringKey {
        unitSystem == .us ? "lbs" : "kg"
    }
}
