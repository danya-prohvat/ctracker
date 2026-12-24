import SwiftUI

/// A round chart marker: filled, with a contrasting ring.
struct WeightChartDot: View {
    let diameter: CGFloat
    let fill: Color
    let ring: Color

    var body: some View {
        Circle()
            .fill(fill)
            .overlay(Circle().strokeBorder(ring, lineWidth: diameter < 7 ? 1 : 2))
            .frame(width: diameter, height: diameter)
    }
}

/// "Goal 76 kg" on the goal rule. It sits on a card-coloured pill and is
/// drawn above the lines, so a weight line that crosses the goal passes
/// behind the text instead of through it.
struct WeightChartGoalLabel: View {
    let text: String

    var body: some View {
        Text(verbatim: text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(Theme.textSecondary)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(Theme.card.opacity(0.92), in: Capsule())
    }
}
