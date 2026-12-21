import SwiftUI

/// "Forecasting your progress" reveal: the weekly weight forecast drawn as a
/// line over a faint track (flat for maintain), then the plan headline
/// ("Reach 65 kg by March 10"). Time runs with the reading direction — the
/// line is mirrored in RTL layouts.
struct BuildingForecastReveal: View {
    let weights: [Double]
    let headline: Text
    let revealed: Bool

    private static let lineStyle = StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                ForecastLine(weights: weights)
                    .stroke(Theme.barTrack, style: Self.lineStyle)
                ForecastLine(weights: weights)
                    .trim(from: 0, to: revealed ? 1 : 0)
                    .stroke(Theme.accent, style: Self.lineStyle)
            }
            .frame(height: 40)
            .flipsForRightToLeftLayoutDirection(true)
            .animation(.easeInOut(duration: 0.9), value: revealed)
            .accessibilityHidden(true)

            headline
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.accentDeep)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The forecast as a polyline: weeks along x, heavier weights higher up.
/// Fewer than two points or no change → a flat line through the middle.
private struct ForecastLine: Shape {
    let weights: [Double]

    func path(in rect: CGRect) -> Path {
        let box = rect.insetBy(dx: 2, dy: 2)
        var path = Path()
        guard weights.count > 1, let low = weights.min(), let high = weights.max(), high > low else {
            path.move(to: CGPoint(x: box.minX, y: box.midY))
            path.addLine(to: CGPoint(x: box.maxX, y: box.midY))
            return path
        }
        let lastIndex = CGFloat(weights.count - 1)
        for (index, weight) in weights.enumerated() {
            let point = CGPoint(
                x: box.minX + box.width * CGFloat(index) / lastIndex,
                y: box.minY + box.height * CGFloat((high - weight) / (high - low))
            )
            if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        return path
    }
}
