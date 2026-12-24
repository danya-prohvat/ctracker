import SwiftUI

/// Totals of a meal (or of the foods ticked in the save form): kcal and the
/// three macros in the quantity sheet's column style, over a split bar by
/// calorie share (P·4 / F·9 / C·4) in the macro colors. Numbers roll when a
/// food is ticked off or a quantity changes.
struct MealSummaryCard: View {
    let items: [SavedMealItem]

    private var totals: MealTotals { MealTotals(items) }

    var body: some View {
        let totals = totals
        VStack(spacing: 16) {
            HStack(alignment: .top, spacing: 0) {
                column(totals.calories, caption: "KCAL", color: Theme.accentLabel, dot: nil)
                column(totals.protein, caption: "PROT", color: Theme.textPrimary, dot: Theme.protein)
                column(totals.fat, caption: "FAT", color: Theme.textPrimary, dot: Theme.fat)
                column(totals.carbs, caption: "CARB", color: Theme.textPrimary, dot: Theme.carbs)
            }
            MealMacroBar(protein: totals.protein, fat: totals.fat, carbs: totals.carbs)
        }
        .padding(.vertical, 18)
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity)
        .glassCard(cornerRadius: 20)
        .animation(.snappy(duration: 0.3), value: totals)
        .accessibilityElement(children: .combine)
    }

    private func column(_ value: Double, caption: LocalizedStringKey,
                        color: Color, dot: Color?) -> some View {
        let shown = value.rounded()
        return VStack(spacing: 3) {
            Text(verbatim: Format.amount(shown))
                .font(.stat(.title2))
                .foregroundStyle(color)
                .contentTransition(.numericText(value: shown))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            HStack(spacing: 4) {
                if let dot {
                    Circle().fill(dot).frame(width: 6, height: 6)
                }
                Text(caption)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// Three-segment calorie-share bar; a plain track while there is nothing to
/// split. Leading-aligned, so it mirrors with the columns in RTL.
private struct MealMacroBar: View {
    let protein: Double
    let fat: Double
    let carbs: Double

    private var segments: [(share: Double, color: Color)] {
        let kcal = [protein * 4, fat * 9, carbs * 4]
        let total = kcal.reduce(0, +)
        guard total > 0 else { return [] }
        return zip(kcal, [Theme.protein, Theme.fat, Theme.carbs]).map { (share: $0 / total, color: $1) }
    }

    var body: some View {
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
                .clipShape(Capsule())
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}

#if DEBUG
#Preview {
    ZStack {
        AppBackground()
        MealSummaryCard(items: MealsPreviewData.breakfastItems)
            .padding(20)
    }
}
#endif
