import SwiftUI

/// "↓ 4.5 kg" capsule: how the weight moved, as an arrow plus the absolute
/// amount (no minus sign — an arrow reads the same in every language and
/// layout direction). Green when the move is toward the goal, neutral gray
/// otherwise — never red or amber: a gain on a "lose" plan is information,
/// not a failure.
struct WeightChangeBadge: View {
    /// Signed change in the user's units (already converted and rounded).
    let delta: Double
    let unitSystem: UnitSystem
    /// The change moves toward the plan's target.
    let isProgress: Bool

    private var amount: String {
        WeightFormat.text(display: abs(delta), unitSystem: unitSystem)
    }

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: delta < 0 ? "arrow.down" : "arrow.up")
                .font(.caption2.weight(.bold))
            Text(verbatim: amount)
                .font(.stat(.caption, .semibold))
        }
        .foregroundStyle(isProgress ? Theme.accentDeep : Theme.textDim)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(isProgress ? Theme.accentSoft : Theme.controlFill, in: Capsule())
        .badgeFit()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(delta < 0 ? Text("Down \(amount)") : Text("Up \(amount)"))
    }
}

#Preview {
    ZStack {
        AppBackground()
        VStack(spacing: 12) {
            WeightChangeBadge(delta: -4.5, unitSystem: .metric, isProgress: true)
            WeightChangeBadge(delta: 1.2, unitSystem: .metric, isProgress: false)
            WeightChangeBadge(delta: 9.9, unitSystem: .us, isProgress: true)
        }
        .padding(20)
        .glassCard()
    }
}
