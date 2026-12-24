import SwiftUI

/// "🏃 +285" in the footer of the calendar's "Avg calories" card: the mean
/// activity bonus that is already inside the card's "/ target" (release 1.1).
/// Same glyph and `Theme.activity` hue as the budget row on Today, so the two
/// read as one thing. The plus is an SF Symbol, not text — a bare "+285"
/// string would flip to "285+" in a right-to-left line.
struct CalendarActivityNote: View {
    /// Mean activity bonus of the averaged days, kcal a day.
    let bonus: Double

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "figure.run")
                .font(.caption2.weight(.bold))
            HStack(spacing: 1) {
                Image(systemName: "plus")
                    .font(.caption2.weight(.bold))
                    .imageScale(.small)
                Text(verbatim: Format.kcal(bonus.rounded()))
                    .font(.stat(.caption, .semibold))
                    .contentTransition(.numericText(value: bonus))
            }
            // The stack would mirror the plus to the wrong side as well.
            .environment(\.layoutDirection, .leftToRight)
        }
        .foregroundStyle(Theme.activity)
        .lineLimit(1)
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Activity adds \(Format.kcal(bonus.rounded())) kcal a day on average"))
    }
}

#Preview {
    ZStack {
        AppBackground()
        CalendarActivityNote(bonus: 285)
            .padding(16)
            .glassCard(cornerRadius: 18)
    }
}
