import SwiftUI

/// Paywall hero: app icon badge, headline and subline. With an onboarding
/// `PaywallContext` the headline names the goal ("Reach 65 kg by March 10").
struct PaywallHeader: View {
    var context: PaywallContext? = nil

    @Environment(\.locale) private var locale

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "chart.pie.fill")
                .font(.largeTitle)
                .foregroundStyle(
                    LinearGradient(
                        colors: [Theme.fabTop, Theme.fabBottom],
                        startPoint: .top, endPoint: .bottom
                    )
                )
                .frame(width: 74, height: 74)
                .background(Circle().fill(Theme.accentSoft))
            title
                .font(.title2.weight(.bold))
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.center)
            subtitle
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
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
