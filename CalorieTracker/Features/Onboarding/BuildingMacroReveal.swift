import SwiftUI

/// "Balancing your macros" reveal: a split bar by calorie share (P·4 / F·9 /
/// C·4, the same split as `MacroSplitRing`) that draws in from the leading
/// edge, and the gram targets rolling up under it in the macro colors.
struct BuildingMacroReveal: View {
    let protein: Double
    let fat: Double
    let carbs: Double
    let revealed: Bool

    private var segments: [(share: Double, color: Color)] {
        let kcal = [protein * 4, fat * 9, carbs * 4]
        let total = kcal.reduce(0, +)
        guard total > 0 else { return [] }
        return zip(kcal, [Theme.protein, Theme.fat, Theme.carbs]).map { (share: $0 / total, color: $1) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            splitBar
            HStack(spacing: 8) {
                column("Protein", grams: protein, tint: Theme.protein)
                column("Fat", grams: fat, tint: Theme.fat)
                column("Carbs", grams: carbs, tint: Theme.carbs)
            }
        }
        .animation(.snappy(duration: 0.7), value: revealed)
    }

    private var splitBar: some View {
        GeometryReader { geo in
            let gaps = CGFloat(max(segments.count - 1, 0)) * 2
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.barTrack)
                HStack(spacing: 2) {
                    ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                        Rectangle()
                            .fill(segment.color)
                            .frame(width: max(0, (geo.size.width - gaps) * segment.share))
                    }
                }
                .frame(width: revealed ? geo.size.width : 0, alignment: .leading)
                .clipShape(Capsule())
            }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
    }

    private func column(_ title: LocalizedStringKey, grams: Double, tint: Color) -> some View {
        let shown = revealed ? grams.rounded() : BuildingPlanCard.rollStart(for: grams)
        return VStack(alignment: .leading, spacing: 1) {
            Text(Format.grams(shown))
                .font(.stat(.headline))
                .foregroundStyle(tint)
                .contentTransition(.numericText(value: shown))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(title)
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
