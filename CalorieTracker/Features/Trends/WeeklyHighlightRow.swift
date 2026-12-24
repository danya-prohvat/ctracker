import SwiftUI

/// One human line of the weekly summary: "Protein goal met on 4 days",
/// "Iron low on 5 of 7 days". A good week gets a green check in the same
/// soft 28 pt circle the nutrient glyphs use, so the rows line up.
struct WeeklyHighlightRow: View {
    let highlight: WeeklyHighlight

    var body: some View {
        HStack(spacing: 12) {
            icon
            text
                .font(.subheadline)
                .foregroundStyle(Theme.textStrong)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private var icon: some View {
        switch highlight {
        case .caloriesOnTarget, .proteinGoalMet:
            Image(systemName: "checkmark")
                .font(.footnote.weight(.bold))
                .foregroundStyle(Theme.accentIcon)
                .frame(width: 28, height: 28)
                .background(Theme.accent.opacity(0.16), in: Circle())
                .accessibilityHidden(true)
        case .low(let shortfall):
            NutrientGlyphCircle(def: shortfall.def)
        }
    }

    private var text: Text {
        switch highlight {
        case .caloriesOnTarget(let days):
            Text("Calories on target on \(days) days")
        case .proteinGoalMet(let days):
            Text("Protein goal met on \(days) days")
        case .low(let shortfall):
            Text("\(Text(shortfall.def.nameKey).fontWeight(.semibold)) low \(shortfall.daysBelow) days out of \(String(shortfall.daysCounted))")
        }
    }
}

#Preview {
    ZStack {
        AppBackground()
        VStack(alignment: .leading, spacing: 10) {
            WeeklyHighlightRow(highlight: .caloriesOnTarget(days: 4))
            WeeklyHighlightRow(highlight: .proteinGoalMet(days: 5))
            if let low = WeeklyReport.preview.watchHighlight {
                WeeklyHighlightRow(highlight: low)
            }
        }
        .padding(22)
        .glassCard()
        .padding(20)
    }
}
