import SwiftUI
import SwiftData

/// The last 30 days of weigh-ins as a tiny trend line on the Today card —
/// a hint of the chart behind it. Lightly smoothed (daily weight is noisy and
/// 60 pt can't show it honestly anyway). Draws nothing with fewer than two
/// days. Time runs with the reading direction, like the weight chart and
/// the onboarding forecast: mirrored in right-to-left layouts.
struct WeightSparkline: View {
    @Query private var entries: [WeightEntry]

    init(sinceKey: String) {
        _entries = Query(
            filter: #Predicate<WeightEntry> { $0.dayKey >= sinceKey },
            sort: \.dayKey, order: .forward
        )
    }

    var body: some View {
        let points = Self.unitPoints(entries.onePerDay)
        if points.count > 1 {
            ZStack {
                SparklineShape(points: points, closed: true)
                    .fill(LinearGradient(colors: [Theme.accent.opacity(0.22), Theme.accent.opacity(0)],
                                         startPoint: .top, endPoint: .bottom))
                SparklineShape(points: points, closed: false)
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                SparklineEndDot(point: points[points.count - 1])
                    .fill(Theme.accent)
            }
            .frame(width: 60, height: 30)
            .flipsForRightToLeftLayoutDirection(true)
            .accessibilityHidden(true)
        }
    }

    /// Days along x and weight along y, both scaled to 0…1 (heavier = higher,
    /// so y is already flipped for drawing). A flat series sits mid-height.
    static func unitPoints(_ entries: [WeightEntry]) -> [CGPoint] {
        let days = entries.compactMap { entry -> (time: Double, kg: Double)? in
            guard let date = DayKey.date(from: entry.dayKey) else { return nil }
            return (date.timeIntervalSinceReferenceDate, entry.weightKg)
        }
        guard days.count > 1, let first = days.first, let last = days.last,
              last.time > first.time else { return [] }
        // Centered three-point average; the ends keep their own value.
        let smooth = days.indices.map { index -> Double in
            guard index > 0, index < days.count - 1 else { return days[index].kg }
            return (days[index - 1].kg + days[index].kg + days[index + 1].kg) / 3
        }
        let low = smooth.min() ?? 0
        let high = smooth.max() ?? 0
        return days.indices.map { index in
            CGPoint(
                x: (days[index].time - first.time) / (last.time - first.time),
                y: high > low ? (high - smooth[index]) / (high - low) : 0.5
            )
        }
    }
}

/// Polyline through unit points, inset so the stroke and the end dot stay
/// inside the frame; `closed` drops to the bottom edge for the soft fill.
private struct SparklineShape: Shape {
    let points: [CGPoint]
    let closed: Bool

    static func place(_ point: CGPoint, in rect: CGRect) -> CGPoint {
        let box = rect.insetBy(dx: 4, dy: 4)
        return CGPoint(x: box.minX + box.width * point.x, y: box.minY + box.height * point.y)
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard let first = points.first, let last = points.last else { return path }
        path.move(to: Self.place(first, in: rect))
        for point in points.dropFirst() {
            path.addLine(to: Self.place(point, in: rect))
        }
        if closed {
            path.addLine(to: CGPoint(x: Self.place(last, in: rect).x, y: rect.maxY))
            path.addLine(to: CGPoint(x: Self.place(first, in: rect).x, y: rect.maxY))
            path.closeSubpath()
        }
        return path
    }
}

/// The newest weigh-in, marked at the end of the line.
private struct SparklineEndDot: Shape {
    let point: CGPoint

    func path(in rect: CGRect) -> Path {
        let center = SparklineShape.place(point, in: rect)
        return Path(ellipseIn: CGRect(x: center.x - 3, y: center.y - 3, width: 6, height: 6))
    }
}
