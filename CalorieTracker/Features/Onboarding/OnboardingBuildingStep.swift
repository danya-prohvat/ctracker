import SwiftUI

/// Onboarding v2 step 14 — the "Building your plan" interlude: ~4.5 s with
/// four checklist lines ticking one after another, then auto-advance to the
/// plan. The plan itself is computed up front; the wait is pure theatre.
extension OnboardingFlow {
    static let buildingLines: [LocalizedStringKey] = [
        "Estimating your metabolism",
        "Balancing your macros",
        "Picking your key nutrients",
        "Forecasting your progress",
    ]

    var buildingStep: some View {
        VStack(spacing: 28) {
            Spacer()
            ProgressView()
                .controlSize(.large)
                .tint(Theme.accent)
            Text("Building your plan")
                .font(.title2.weight(.bold))
                .foregroundStyle(Theme.textPrimary)
            VStack(alignment: .leading, spacing: 14) {
                ForEach(Array(Self.buildingLines.enumerated()), id: \.offset) { index, line in
                    buildingRow(line, done: index < buildPhase, active: index == buildPhase)
                }
            }
            .padding(20)
            .glassCard(cornerRadius: Theme.cornerRadius)
            Spacer()
        }
        .padding(.horizontal, 20)
        .contentColumn()
        .task {
            buildPhase = 0
            computePlan()
            for phase in 1...Self.buildingLines.count {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: 0.25)) { buildPhase = phase }
            }
            try? await Task.sleep(for: .seconds(0.5))
            guard !Task.isCancelled else { return }
            advance()
        }
    }

    private func buildingRow(_ line: LocalizedStringKey, done: Bool, active: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .foregroundStyle(done ? Theme.accent : Theme.textTertiary)
                .contentTransition(.symbolEffect(.replace))
            Text(line)
                .font(.subheadline.weight(done || active ? .semibold : .regular))
                .foregroundStyle(done ? Theme.textPrimary : Theme.textSecondary)
            Spacer(minLength: 0)
        }
    }
}
