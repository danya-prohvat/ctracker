import SwiftUI

/// Read-only calories card of the plan screen (Stage 3): the same
/// `MacroSplitRing` + legend as the editor, plus the gram targets, with no
/// steppers — editing lives behind "Adjust manually".
struct PlanRingCard: View {
    let calories: Double
    let protein: Double
    let fat: Double
    let carbs: Double

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                MacroSplitRing(protein: protein, fat: fat, carbs: carbs, lineWidth: 13)
                VStack(spacing: 2) {
                    Text(Format.kcal(calories))
                        .font(.stat(.largeTitle))
                        .foregroundStyle(Theme.textPrimary)
                        .multilineTextAlignment(.center)
                        .contentTransition(.numericText())
                        .animation(.easeOut(duration: 0.2), value: calories)
                    Text("kcal / day")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .frame(width: 150, height: 150)

            MacroSplitLegend(protein: protein, fat: fat, carbs: carbs)

            HStack(spacing: 0) {
                gramColumn("Protein", grams: protein, tint: Theme.protein)
                gramColumn("Fat", grams: fat, tint: Theme.fat)
                gramColumn("Carbs", grams: carbs, tint: Theme.carbs)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 22)
        .padding(.top, 22)
        .padding(.bottom, 18)
        .glassCard(cornerRadius: 20)
    }

    private func gramColumn(_ title: LocalizedStringKey, grams: Double, tint: Color) -> some View {
        VStack(spacing: 2) {
            Text(Format.grams(grams))
                .font(.stat(.headline))
                .foregroundStyle(tint)
                .multilineTextAlignment(.center)
                .contentTransition(.numericText())
                .animation(.easeOut(duration: 0.2), value: grams)
            Text(title)
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    ZStack {
        AppBackground()
        PlanRingCard(calories: 2102, protein: 126, fat: 58, carbs: 269)
            .padding(20)
    }
}
