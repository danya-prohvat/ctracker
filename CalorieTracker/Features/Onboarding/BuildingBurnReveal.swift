import SwiftUI

/// "Estimating your metabolism" reveal: the daily burn (TDEE) rolling up to
/// its value — what the plan's deficit or surplus is counted from.
struct BuildingBurnReveal: View {
    let kcal: Double
    let revealed: Bool

    private var shown: Double {
        revealed ? kcal.rounded() : BuildingPlanCard.rollStart(for: kcal)
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(Format.kcal(shown))
                .font(.stat(.title2))
                .foregroundStyle(Theme.textPrimary)
                .contentTransition(.numericText(value: shown))
            Text("kcal / day")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
        }
        .animation(.snappy(duration: 0.7), value: revealed)
    }
}
