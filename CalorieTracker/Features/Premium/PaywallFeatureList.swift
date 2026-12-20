import SwiftUI

/// Value-proposition card on the paywall (spec §9). With an onboarding
/// `PaywallContext` the first row names the user's key nutrients (Stage 3).
struct PaywallFeatureList: View {
    var context: PaywallContext? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let keyRow {
                PaywallFeatureRow(icon: "leaf.fill",
                                  title: keyRow,
                                  subtitle: "Your key nutrients, unlocked and tracked daily.")
            }
            PaywallFeatureRow(icon: "pills.fill",
                              title: Text("All 37 vitamins & minerals"),
                              subtitle: "The complete micronutrient picture, every day.")
            PaywallFeatureRow(icon: "barcode.viewfinder",
                              title: Text("Ad-free scanning"),
                              subtitle: "Scan as much as you like, no ad breaks.")
            PaywallFeatureRow(icon: "calendar",
                              title: Text("Full calendar history"),
                              subtitle: "Look back further than 30 days.")
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Theme.cornerRadius)
                .fill(Theme.card)
                .shadow(color: Theme.cardShadow, radius: 8, y: 2)
        )
    }

    /// "Track Iron, Vitamin B12 and Magnesium" — fewer names when fewer exist.
    private var keyRow: Text? {
        let names = (context?.keyNutrientDefs ?? []).map { Text($0.nameKey) }
        switch names.count {
        case 0: return nil
        case 1: return Text("Track \(names[0])")
        case 2: return Text("Track \(names[0]) and \(names[1])")
        default: return Text("Track \(names[0]), \(names[1]) and \(names[2])")
        }
    }
}

private struct PaywallFeatureRow: View {
    let icon: String
    let title: Text
    let subtitle: LocalizedStringKey

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 36, height: 36)
                .background(RoundedRectangle(cornerRadius: 10).fill(Theme.accentSoft))
            VStack(alignment: .leading, spacing: 2) {
                title
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: 0)
        }
    }
}
