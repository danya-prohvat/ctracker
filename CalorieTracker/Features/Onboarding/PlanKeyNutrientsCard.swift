import SwiftUI

/// "Your key nutrients" card of the plan screen (Stage 3): up to five rows
/// from the chosen focuses with their daily goals. Free users see the free
/// rows tagged "Free" and the rest with a blurred goal and a lock (tap →
/// paywall); premium users see everything open. Caption: the focuses behind it.
struct PlanKeyNutrientsCard: View {
    let settings: UserSettings
    let focuses: [NutrientFocus]
    let isPremium: Bool
    let onLockedTap: () -> Void

    private var ids: [String] { KeyNutrientMapper.keyNutrientIDs(for: focuses) }
    private var defs: [NutrientDef] { ids.compactMap(NutrientCatalog.def) }
    private var freeKeyID: String? { NutrientAccessPolicy.freeKeyNutrientID(keyNutrientIDs: ids) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(spacing: 0) {
                Text("Your key nutrients")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 6)
                ForEach(Array(defs.enumerated()), id: \.element.id) { index, def in
                    if index > 0 { SettingsRowDivider() }
                    row(def)
                }
            }
            .glassCard(cornerRadius: Theme.cornerRadius)

            if !focuses.isEmpty {
                Text("Based on: \(focusList)")
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
                    .padding(.horizontal, 6)
            }
        }
    }

    private func isFree(_ id: String) -> Bool {
        PremiumGate.freeNutrientIDs.contains(id) || id == freeKeyID
    }

    @ViewBuilder
    private func row(_ def: NutrientDef) -> some View {
        let unlocked = isPremium || isFree(def.id)
        if unlocked {
            // Not a disabled button: that dimmed the one row the free plan
            // really has, next to vivid locked ones.
            rowLabel(def, unlocked: true)
                .accessibilityElement(children: .combine)
        } else {
            Button(action: onLockedTap) { rowLabel(def, unlocked: false) }
                .buttonStyle(.plain)
                .accessibilityValue(Text("Locked, available with Premium"))
        }
    }

    private func rowLabel(_ def: NutrientDef, unlocked: Bool) -> some View {
        HStack(spacing: 12) {
                NutrientGlyphCircle(def: def, locked: !unlocked)
                HStack(spacing: 6) {
                    Text(def.nameKey)
                        .font(.callout)
                        .foregroundStyle(Theme.textPrimary)
                    if !isPremium, unlocked {
                        Text("Free")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Theme.accentDeep)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Theme.accentSoft, in: Capsule())
                            .badgeFit()
                    }
                }
                Spacer(minLength: 8)
                goalText(def)
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
                    .blur(radius: unlocked ? 0 : 4)
                    .accessibilityHidden(!unlocked)
                if !unlocked {
                    Image(systemName: "lock.fill")
                        .font(.footnote)
                        .foregroundStyle(Theme.textTertiary)
                }
            }
        .settingsIconRowPadding()
        .contentShape(Rectangle())
    }

    private func goalText(_ def: NutrientDef) -> Text {
        guard let goal = settings.goal(for: def.id) else { return Text(verbatim: "—") }
        let norm = Format.nutrient(goal, unit: def.unit)
        return def.kind == .limit ? Text("\(norm) · daily limit") : Text("\(norm) · daily goal")
    }

    /// "Energy, Sleep" as one localized Text.
    private var focusList: Text {
        focuses.map { Text($0.label) }.reduce(nil) { acc, next in
            acc.map { $0 + Text(verbatim: ", ") + next } ?? next
        } ?? Text(verbatim: "")
    }
}

#Preview {
    ZStack {
        AppBackground()
        PlanKeyNutrientsCard(settings: UserSettings(), focuses: [.energy, .sleep], isPremium: false) {}
            .padding(20)
    }
    .modelContainer(PreviewData.container)
}
