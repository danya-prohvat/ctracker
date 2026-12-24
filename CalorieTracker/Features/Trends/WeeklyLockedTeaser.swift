import SwiftUI

/// The Premium entry point of the weekly card (free tier): a key nutrient
/// that ran low last week, shown the way `LockedNutrientRow` teases — glyph
/// with a lock badge and the name readable, the finding rendered from the
/// real data but blurred. Its own soft-green strip under the card (the look
/// of `NutrientsUpsellCard`), so the tap goes to the paywall while the card
/// above opens the report. VoiceOver never hears the finding.
struct WeeklyLockedTeaser: View {
    let shortfall: NutrientShortfall
    let action: () -> Void

    /// Grows with Dynamic Type, so the finding stays unreadable at any size.
    @ScaledMetric(relativeTo: .caption) private var blurRadius: CGFloat = 4

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                NutrientGlyphCircle(def: shortfall.def, locked: true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(shortfall.def.nameKey)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.accentDeep)
                        .lineLimit(1)
                    Text("Low \(shortfall.daysBelow) days out of \(String(shortfall.daysCounted))")
                        .font(.caption)
                        .foregroundStyle(Theme.accentLabel)
                        .lineLimit(1)
                        .blur(radius: blurRadius)
                }
                Spacer(minLength: 12)
                Image(systemName: "lock.fill")
                    .font(.footnote)
                    .foregroundStyle(Theme.accentLabel)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
            .background(Theme.accentSoft,
                        in: RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressableCard)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(shortfall.def.nameKey))
        .accessibilityValue("Locked, available with Premium")
        .accessibilityAddTraits(.isButton)
    }
}

#Preview {
    ZStack {
        AppBackground()
        if let teaser = WeeklyReport.preview.lockedTeaser {
            WeeklyLockedTeaser(shortfall: teaser) {}
                .padding(20)
        }
    }
}
