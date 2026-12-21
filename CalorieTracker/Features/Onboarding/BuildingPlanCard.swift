import SwiftUI

/// The card of the "Building your plan" interlude (redesigned 2026-12-21,
/// replaces a spinner over four bare checkmarks): four stages, each a tile
/// that pulses while it runs and turns into a filled checkmark, with the
/// user's real numbers materialising under it — daily burn, macro split,
/// key nutrients, weight forecast. Pending stages show their content as a
/// redacted skeleton, so the card never changes height mid-animation.
/// The plan is computed up front; the timing lives in `OnboardingBuildingStep`.
struct BuildingPlanCard: View {
    /// What the stages reveal, taken from the computed plan.
    struct Snapshot {
        var tdee: Double = 0
        var protein: Double = 0
        var fat: Double = 0
        var carbs: Double = 0
        var nutrientIDs: [String] = []
        var forecastKg: [Double] = []
    }

    enum StageState { case pending, active, done }

    static let stageCount = 4

    /// Index of the running stage; `stageCount` = all done.
    let phase: Int
    let snapshot: Snapshot
    /// "Reach 65 kg by March 10" / "Keep 70 kg with ease" (the plan headline).
    let headline: Text

    var body: some View {
        VStack(spacing: 0) {
            BuildingStageRow(icon: "flame.fill", title: "Estimating your metabolism", state: state(0)) {
                BuildingBurnReveal(kcal: snapshot.tdee, revealed: revealed(0))
            }
            divider
            BuildingStageRow(icon: "chart.pie.fill", title: "Balancing your macros", state: state(1)) {
                BuildingMacroReveal(protein: snapshot.protein, fat: snapshot.fat,
                                    carbs: snapshot.carbs, revealed: revealed(1))
            }
            divider
            BuildingStageRow(icon: "leaf.fill", title: "Picking your key nutrients", state: state(2)) {
                BuildingNutrientsReveal(ids: snapshot.nutrientIDs, revealed: revealed(2))
            }
            divider
            BuildingStageRow(icon: "chart.xyaxis.line", title: "Forecasting your progress", state: state(3)) {
                BuildingForecastReveal(weights: snapshot.forecastKg, headline: headline,
                                       revealed: revealed(3))
            }
        }
        .padding(.vertical, 4)
        .glassCard(cornerRadius: 20)
    }

    private var divider: some View {
        SettingsRowDivider().padding(.leading, 16)
    }

    private func state(_ index: Int) -> StageState {
        if index < phase { return .done }
        return index == phase ? .active : .pending
    }

    private func revealed(_ index: Int) -> Bool { index <= phase }

    /// Where a number starts rolling from: the same count of digits, lowest
    /// value (2 100 → 1 000, 58 → 10), so the redacted skeleton and the real
    /// number are the same width and `numericText` still rolls the digits.
    static func rollStart(for value: Double) -> Double {
        guard value >= 1 else { return 0 }
        return pow(10, floor(log10(value.rounded())))
    }
}

#Preview {
    ZStack {
        AppBackground()
        BuildingPlanCard(
            phase: 2,
            snapshot: .init(tdee: 2140, protein: 126, fat: 58, carbs: 269,
                            nutrientIDs: ["iron", "calcium", "vitaminD"],
                            forecastKg: [76, 75.2, 74.4, 73.8, 73.1, 72.4, 71.7, 71, 70.3, 70]),
            headline: Text(verbatim: "Reach 70 kg by March 14")
        )
        .padding(20)
    }
}
