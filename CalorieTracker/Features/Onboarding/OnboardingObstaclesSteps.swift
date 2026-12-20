import SwiftUI

/// Onboarding v2 steps 9 and 12: "What stopped you before?" (multi-select)
/// and "How we can help" — one line per chosen obstacle, naming only
/// features the app really has (`OnboardingObstacle.help`).
extension OnboardingFlow {

    // Step 9 — Obstacles.
    var obstaclesStep: some View {
        stepScaffold(
            title: "What stopped you before?",
            subtitle: "Pick all that apply."
        ) {
            VStack(spacing: 10) {
                ForEach(OnboardingObstacle.allCases) { option in
                    OnboardingOptionRow(
                        icon: option.icon,
                        title: option.label,
                        selected: obstacles.contains(option),
                        showsCheckmark: true
                    ) {
                        withAnimation(.easeOut(duration: 0.15)) {
                            if obstacles.contains(option) {
                                obstacles.remove(option)
                            } else {
                                obstacles.insert(option)
                            }
                        }
                    }
                }
            }
        } footer: {
            OnboardingPrimaryButton(title: "Continue") { advance() }
        }
    }

    /// Help lines for the chosen obstacles, in catalog order, deduplicated.
    /// No obstacle picked → the rings line, so the step is never empty.
    var helpLines: [OnboardingHelpLine] {
        let chosen = OnboardingObstacle.allCases.filter { obstacles.contains($0) }
        let source = chosen.isEmpty ? [OnboardingObstacle.unknownIntake] : chosen
        var seen = Set<OnboardingHelpLine>()
        return source.map(\.help).filter { seen.insert($0).inserted }
    }

    // Step 12 — How we can help.
    var helpStep: some View {
        stepScaffold(title: "How we can help") {
            VStack(spacing: 10) {
                ForEach(helpLines, id: \.self) { line in
                    helpRow(line)
                }
            }
        } footer: {
            OnboardingPrimaryButton(title: "Continue") { advance() }
        }
    }

    private func helpRow(_ line: OnboardingHelpLine) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: line.icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 36, height: 36)
                .background(RoundedRectangle(cornerRadius: 10).fill(Theme.accentSoft))
            VStack(alignment: .leading, spacing: 3) {
                Text(line.title)
                    .font(.headline)
                    .foregroundStyle(Theme.textPrimary)
                Text(line.body)
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .glassCard(cornerRadius: Theme.cornerRadius)
    }
}
