import SwiftUI

/// Onboarding v2 step 14 — the "Building your plan" interlude (redesigned
/// 2026-12-21): `BuildingPlanCard` runs its four stages ~1.2 s apart, each
/// revealing the user's real numbers, with a soft tap as a stage completes;
/// then auto-advance to the plan. The plan is computed up front — the wait
/// is pure theatre, the numbers are not.
extension OnboardingFlow {
    static let buildingStageDuration = 1.2
    static let buildingHoldAfterLastStage = 1.0

    var buildingStep: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 24) {
                    Text("Building your plan")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(Theme.textPrimary)
                        .multilineTextAlignment(.center)
                    BuildingPlanCard(phase: buildPhase, snapshot: buildingSnapshot, headline: planTitle)
                }
                .padding(.horizontal, 20)
                .contentColumn()
                .padding(.vertical, 24)
                .frame(minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.6), trigger: buildPhase) { _, new in
            new > 0
        }
        .task {
            buildPhase = 0
            computePlan()
            for phase in 1...BuildingPlanCard.stageCount {
                try? await Task.sleep(for: .seconds(Self.buildingStageDuration))
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: 0.25)) { buildPhase = phase }
            }
            try? await Task.sleep(for: .seconds(Self.buildingHoldAfterLastStage))
            guard !Task.isCancelled else { return }
            advance()
        }
    }

    /// The computed plan as the card's numbers; the key nutrients fall back
    /// to the always-free set if no focus came through.
    var buildingSnapshot: BuildingPlanCard.Snapshot {
        var ids = KeyNutrientMapper.keyNutrientIDs(for: focuses)
        if ids.isEmpty {
            ids = NutrientCatalog.all.map(\.id).filter(PremiumGate.freeNutrientIDs.contains)
        }
        guard let result = planResult else {
            return BuildingPlanCard.Snapshot(nutrientIDs: ids)
        }
        return BuildingPlanCard.Snapshot(
            tdee: result.tdee,
            protein: planProtein,
            fat: planFat,
            carbs: planCarbs,
            nutrientIDs: Array(ids.prefix(5)),
            forecastKg: result.weightForecast.map(\.weightKg)
        )
    }
}
