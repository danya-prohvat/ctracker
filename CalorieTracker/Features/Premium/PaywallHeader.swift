import SwiftUI

/// Paywall hero: app icon badge, headline and subline. With an onboarding
/// `PaywallContext` the headline names the goal ("Reach 65 kg by March 10").
/// When space runs out the icon badge steps aside (`PaywallMetrics.showsHero`)
/// so the plans and the main button stay on the first screen.
struct PaywallHeader: View {
    var context: PaywallContext? = nil
    var metrics: PaywallMetrics = .airy

    @Environment(\.locale) private var locale

    var body: some View {
        VStack(spacing: 6) {
            if metrics.showsHero {
                Image(systemName: "chart.pie.fill")
                    .resizable()
                    .scaledToFit()
                    .frame(width: metrics.heroSize * 0.46, height: metrics.heroSize * 0.46)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Theme.fabTop, Theme.fabBottom],
                            startPoint: .top, endPoint: .bottom
                        )
                    )
                    .frame(width: metrics.heroSize, height: metrics.heroSize)
                    .background(Circle().fill(Theme.accentSoft))
                    .padding(.bottom, 6)
                    .accessibilityHidden(true)
            }
            title
                .font(.title2.weight(.bold))
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            subtitle
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var title: Text {
        guard let context else { return Text("Unlock the full nutrition picture") }
        if context.goal != .maintain, let date = context.goalDate {
            return Text("Reach \(context.targetWeightText) by \(GoalDateFormat.string(date, locale: locale))")
        }
        return Text("Your full plan is ready")
    }

    private var subtitle: Text {
        context == nil
            ? Text("Go beyond calories and macros with Premium.")
            : Text("Premium unlocks every part of your plan.")
    }
}
