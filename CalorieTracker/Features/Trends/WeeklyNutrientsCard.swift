import SwiftUI

/// "Nutrients to watch" of the weekly report: goal nutrients that ran low on
/// at least half of the days that had data, worst first. Rows are the app's
/// own — `NutrientProgressRow` with the week's daily average, plus how many
/// days were low; a key nutrient the free tier only teases is the blurred
/// `LockedNutrientRow`, and its tap opens the paywall.
struct WeeklyNutrientsCard: View {
    let shortfalls: [NutrientShortfall]
    let onLockedTap: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(spacing: 16) {
                ForEach(shortfalls) { shortfall in
                    if shortfall.locked {
                        LockedNutrientRow(def: shortfall.def, consumed: shortfall.average,
                                          goal: shortfall.goal, onTap: onLockedTap)
                    } else {
                        row(shortfall)
                    }
                }
            }
            .padding(20)
            .glassCard(cornerRadius: 18)

            Text("Daily averages for the week, against your goals.")
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
                .padding(.horizontal, 6)
        }
    }

    private func row(_ shortfall: NutrientShortfall) -> some View {
        HStack(alignment: .top, spacing: 12) {
            NutrientGlyphCircle(def: shortfall.def)
            VStack(alignment: .leading, spacing: 6) {
                NutrientProgressRow(def: shortfall.def, consumed: shortfall.average, goal: shortfall.goal)
                Text("Low \(shortfall.daysBelow) days out of \(String(shortfall.daysCounted))")
                    .font(.caption2)
                    .foregroundStyle(Theme.textTertiary)
            }
        }
    }
}

#Preview {
    ZStack {
        AppBackground()
        WeeklyNutrientsCard(shortfalls: WeeklyReport.preview.watchList) {}
            .padding(20)
    }
}
