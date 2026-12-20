import SwiftUI

/// Teaser row for a key nutrient the free tier can't track yet: glyph with a
/// lock badge and the name stay readable, the value and bar are rendered
/// from the real data but blurred, a lock sits where the number would be,
/// and the whole row opens the paywall. VoiceOver never hears the number.
struct LockedNutrientRow: View {
    let def: NutrientDef
    let consumed: Double?
    let goal: Double?
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .top, spacing: 12) {
                NutrientGlyphCircle(def: def, locked: true)
                VStack(alignment: .leading, spacing: 7) {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(def.nameKey)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.textStrong)
                                .lineLimit(1)
                            Text(def.kind == .limit ? "Limit" : "Goal")
                                .font(.caption2)
                                .foregroundStyle(Theme.textTertiary)
                        }
                        Spacer(minLength: 8)
                        HStack(spacing: 6) {
                            valueText
                                .font(.stat(.footnote, .medium))
                                .foregroundStyle(Theme.textSecondary)
                                .lineLimit(1)
                                .blur(radius: 5)
                            Image(systemName: "lock.fill")
                                .font(.footnote)
                                .foregroundStyle(Theme.textTertiary)
                        }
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
                        .blur(radius: 3)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // The blurred number must stay invisible to assistive tech too.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(def.nameKey))
        .accessibilityValue("Locked, available with Premium")
        .accessibilityAddTraits(.isButton)
    }

    private var share: CGFloat {
        guard let consumed, let goal, goal > 0 else { return 0.35 }
        return CGFloat(min(consumed / goal, 1))
    }

    private var valueText: Text {
        guard let consumed else { return Text(verbatim: "—") }
        guard let goal, goal > 0 else { return Text(verbatim: Format.nutrient(consumed, unit: def.unit)) }
        return Text(verbatim: "\(Format.amount(consumed)) / \(Format.nutrient(goal, unit: def.unit))")
    }
}

#Preview {
    ZStack {
        AppBackground()
        VStack(spacing: 16) {
            if let iron = NutrientCatalog.def("iron") {
                LockedNutrientRow(def: iron, consumed: 7.4, goal: 18) {}
            }
            if let b12 = NutrientCatalog.def("vitaminB12") {
                LockedNutrientRow(def: b12, consumed: nil, goal: 2.4) {}
            }
        }
        .padding(22)
        .glassCard()
        .padding(20)
    }
}
