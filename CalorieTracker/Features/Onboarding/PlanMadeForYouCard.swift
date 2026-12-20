import SwiftUI

/// "Made for you" card of the plan screen (Stage 3): two feature lines
/// derived from the obstacles picked on step 9 — only things the app really
/// does (`OnboardingObstacle.help`).
struct PlanMadeForYouCard: View {
    let lines: [OnboardingHelpLine]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Made for you")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.textPrimary)
            ForEach(lines, id: \.self) { line in
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: line.icon)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 30, height: 30)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.accentSoft))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(line.title)
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Theme.textPrimary)
                        Text(line.body)
                            .font(.footnote)
                            .foregroundStyle(Theme.textSecondary)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: Theme.cornerRadius)
    }
}

#Preview {
    ZStack {
        AppBackground()
        PlanMadeForYouCard(lines: [OnboardingObstacle.noTime.help, OnboardingObstacle.motivation.help])
            .padding(20)
    }
}
