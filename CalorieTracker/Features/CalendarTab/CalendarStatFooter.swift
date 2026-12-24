import SwiftUI

/// Bottom line of a calendar stat card: the averaged period ("December",
/// "21–27 Dec 2026") and, on the "Avg calories" card of a period with
/// activity, the `CalendarActivityNote` at the trailing edge.
///
/// The line never wraps — a second line would make one card of the pair
/// taller than its neighbour. Where the period and the note do not fit
/// together (a week range in a half-width card) the note stays: the period
/// is still in the grid's header and on the other three cards.
struct CalendarStatFooter: View {
    /// Localized label of the averaged period.
    let period: Text
    /// Mean activity bonus inside the card's target; below 1 kcal = no note.
    var activityBonus = 0.0

    var body: some View {
        if activityBonus >= 1 {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) {
                    periodLabel.fixedSize()
                    Spacer(minLength: 0)
                    CalendarActivityNote(bonus: activityBonus)
                }
                CalendarActivityNote(bonus: activityBonus)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            periodLabel
        }
    }

    private var periodLabel: some View {
        period
            .font(.caption)
            .foregroundStyle(Theme.textTertiary)
    }
}

#Preview {
    ZStack {
        AppBackground()
        VStack(alignment: .leading, spacing: 16) {
            CalendarStatFooter(period: Text(verbatim: "December"), activityBonus: 317)
            CalendarStatFooter(period: Text(verbatim: "21–27 Dec 2026"), activityBonus: 306)
            CalendarStatFooter(period: Text(verbatim: "21–27 Dec 2026"))
        }
        .frame(width: 150, alignment: .leading)
        .padding(16)
        .glassCard(cornerRadius: 18)
    }
}
