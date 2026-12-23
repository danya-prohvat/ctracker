import SwiftUI

/// "Goal 2,000 + Activity 320 = Budget 2,320" — the line under the calorie
/// ring that says why the day's number is bigger than the goal (release 1.1,
/// user decision 2026-12-23). `DaySummaryCard` shows it only while the day
/// has an activity bonus above zero; without one the card is unchanged.
///
/// The three numbers come from `CalorieBudget` — the row never adds them up
/// itself; `CalorieBudgetEquation` lays them out. Tapping the row says where
/// the activity number is from ("Apple Health · active energy"); VoiceOver
/// reads that as the hint.
struct CalorieBudgetRow: View {
    let goal: Double
    let bonus: Double
    let budget: Double

    #if DEBUG
    // `-debugActivitySource 1` starts with the source line open (screenshots).
    @State private var showsSource = UserDefaults.standard.bool(forKey: "debugActivitySource")
    #else
    @State private var showsSource = false
    #endif

    var body: some View {
        VStack(spacing: 10) {
            CalorieBudgetEquation(goal: goal, bonus: bonus, budget: budget)

            if showsSource {
                sourceLine
                    .transition(.opacity)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.snappy) { showsSource.toggle() }
        }
        .sensoryFeedback(.selection, trigger: showsSource)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Goal \(Format.kcal(goal)) plus activity \(Format.kcal(bonus)) equals \(Format.kcal(budget)) kcal"))
        .accessibilityHint(Text("Apple Health · active energy"))
    }

    /// Where the activity number comes from — shown on tap, one quiet line.
    private var sourceLine: some View {
        HStack(spacing: 5) {
            Image(systemName: "heart.fill")
                .font(.caption2)
                .foregroundStyle(Theme.activity)
            Text("Apple Health · active energy")
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    ZStack {
        AppBackground()
        VStack(spacing: 18) {
            CalorieBudgetRow(goal: 2000, bonus: 320, budget: 2320)
            CalorieBudgetRow(goal: 10000, bonus: 1250, budget: 11250)
        }
        .padding(22)
        .glassCard()
        .padding(20)
    }
}

#Preview("Dark, RTL ar") {
    ZStack {
        AppBackground()
        CalorieBudgetRow(goal: 2000, bonus: 320, budget: 2320)
            .padding(22)
            .glassCard()
            .padding(20)
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
    .preferredColorScheme(.dark)
}
