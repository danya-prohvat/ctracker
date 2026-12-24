import SwiftUI

/// "Nutrients to watch": the tracked nutrients that stayed under their goal
/// on some of the period's days — the user's own ones first (worst first),
/// then the key nutrients the free tier only teases, drawn as the app's
/// usual blurred `LockedNutrientRow` → paywall. Nothing short is a reward,
/// not an empty state; no nutrient data at all gets a short explanation.
struct TrendsNutrientsCard: View {
    let shortfalls: [NutrientShortfall]
    /// False when no logged food carried data for a tracked goal nutrient.
    let hasData: Bool
    let onLockedTap: () -> Void

    @State private var expanded = false

    private static let collapsedRows = 5

    /// Readable rows before teasers; each group keeps `TrendsMath`'s order.
    private var ordered: [NutrientShortfall] {
        shortfalls.filter { !$0.locked } + shortfalls.filter(\.locked)
    }

    private var visible: [NutrientShortfall] {
        expanded ? ordered : Array(ordered.prefix(Self.collapsedRows))
    }

    var body: some View {
        TrendsCard(icon: "eye.fill", tint: TrendsTint.nutrients, title: "Nutrients to watch") {
            if !shortfalls.isEmpty {
                VStack(spacing: 16) {
                    ForEach(visible) { shortfall in
                        if shortfall.locked {
                            LockedNutrientRow(def: shortfall.def, consumed: shortfall.average,
                                              goal: shortfall.goal, onTap: onLockedTap)
                        } else {
                            TrendsShortfallRow(shortfall: shortfall)
                        }
                    }
                    if ordered.count > Self.collapsedRows { expandButton }
                }
            } else if hasData {
                message(icon: "checkmark.seal.fill", tint: Theme.accent, fill: Theme.accentSoft,
                        title: "Nothing running low",
                        text: "No nutrient you track fell short of its goal. Nice work!")
            } else {
                message(icon: "leaf.fill", tint: Theme.emptyCircleRingMuted, fill: Theme.emptyCircleFillMuted,
                        title: "Nothing to show yet",
                        text: "Log foods that list their nutrients, like scanned products, to see what you keep missing.")
            }
        }
    }

    private var expandButton: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) { expanded.toggle() }
        } label: {
            HStack(spacing: 4) {
                if expanded {
                    Text("Show less")
                } else {
                    Text("Show all \(ordered.count)")
                }
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.semibold))
                    .rotationEffect(.degrees(expanded ? 180 : 0))
            }
            .font(.footnote.weight(.medium))
            .foregroundStyle(Theme.accentLabel)
            .frame(maxWidth: .infinity)
            .padding(.top, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func message(icon: String, tint: Color, fill: Color,
                         title: LocalizedStringKey, text: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.title3)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(tint)
                .frame(width: 44, height: 44)
                .background(fill, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(Theme.textPrimary)
                Text(text)
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// One readable shortfall: the nutrient's glyph and name, the plain-words
/// count ("Below goal 5 of 7 days"), the average against the goal and the
/// same bar the day summary draws for a goal nutrient.
struct TrendsShortfallRow: View {
    let shortfall: NutrientShortfall

    private var def: NutrientDef { shortfall.def }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            NutrientGlyphCircle(def: def)
            VStack(alignment: .leading, spacing: 7) {
                // The caption has the full width: beside the value it wrapped.
                VStack(alignment: .leading, spacing: 1) {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(def.nameKey)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.textStrong)
                            .lineLimit(1)
                        Spacer(minLength: 8)
                        Text(verbatim: "\(Format.amount(shortfall.average)) / \(Format.nutrient(shortfall.goal, unit: def.unit))")
                            .font(.stat(.footnote, .medium))
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    Text("Below goal \(shortfall.daysBelow) days out of \(String(shortfall.daysCounted))")
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                }
                Capsule()
                    .fill(Theme.barTrack)
                    .overlay(alignment: .leading) {
                        GeometryReader { geo in
                            Capsule()
                                .fill(Theme.microBar)
                                .frame(width: max(3, geo.size.width * share))
                        }
                    }
                    .frame(height: 6)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var share: CGFloat {
        guard shortfall.goal > 0 else { return 0 }
        return CGFloat(min(max(shortfall.average / shortfall.goal, 0), 1))
    }
}
