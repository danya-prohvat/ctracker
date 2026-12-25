import SwiftUI
import SwiftData

/// "Key nutrients" block of the day summary card (onboarding v2 Stage 2):
/// always expanded, up to five rows in key-nutrient order, above the
/// collapsed "Nutrients" expander. Unlocked rows reuse `NutrientProgressRow`;
/// teaser rows (`LockedNutrientRow`) blur the value and open the paywall.
/// "Edit" opens the focus picker. Embed inside the card's VStack — it draws
/// its own hairline top border like `VitaminsMineralsSection`.
struct KeyNutrientsSection: View {
    let entries: [DiaryEntry]
    let settings: UserSettings

    @State private var showPaywall = false
    @State private var showPicker = false

    private var defs: [NutrientDef] { settings.keyNutrientIDs.compactMap(NutrientCatalog.def) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rectangle()
                .fill(Theme.separator)
                .frame(height: 1)

            header
                .padding(.top, 16)

            VStack(spacing: 16) {
                ForEach(defs) { def in
                    row(def)
                }
            }
            .padding(.top, 16)

            if hasPartialData {
                Text("No data for some foods")
                    .font(.caption2)
                    .foregroundStyle(Theme.textTertiary)
                    .padding(.top, 10)
            }
        }
        .adaptiveSheet(isPresented: $showPaywall) {
            PaywallView(placement: .keyNutrients)
        }
        .adaptiveSheet(isPresented: $showPicker) {
            FocusPickerSheet(settings: settings)
        }
        .preference(key: CardModalOpenKey.self, value: showPaywall || showPicker)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Key nutrients")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text("From your focuses")
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
            }
            Spacer(minLength: 8)
            Button("Edit") { showPicker = true }
                .font(.footnote.weight(.medium))
                .foregroundStyle(Theme.accentLabel)
        }
    }

    @ViewBuilder
    private func row(_ def: NutrientDef) -> some View {
        switch NutrientAccessPolicy.access(def.id, settings: settings) {
        case .unlocked:
            HStack(alignment: .top, spacing: 12) {
                NutrientGlyphCircle(def: def)
                NutrientProgressRow(def: def, consumed: consumed(def.id), goal: settings.goal(for: def.id))
            }
        case .teaser, .locked:
            LockedNutrientRow(def: def, consumed: consumed(def.id), goal: settings.goal(for: def.id)) {
                showPaywall = true
            }
        }
    }

    /// Same semantics as the nutrients expander: nil = entries exist but none
    /// carries this nutrient ("—"); an empty day is a real 0.
    private func consumed(_ id: String) -> Double? {
        if entries.isEmpty { return 0 }
        let values = entries.compactMap { $0.microValue(id) }
        return values.isEmpty ? nil : values.reduce(0, +)
    }

    /// Some — but not all — of the day's entries lack data for a key nutrient.
    private var hasPartialData: Bool {
        guard !entries.isEmpty else { return false }
        return defs.contains { def in
            let withData = entries.filter { $0.microValue(def.id) != nil }.count
            return withData > 0 && withData < entries.count
        }
    }
}
