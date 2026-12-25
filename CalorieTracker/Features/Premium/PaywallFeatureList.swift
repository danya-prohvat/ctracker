import SwiftUI

/// Value card of the paywall: what Premium gives, strongest first, one line
/// per benefit (release 1.1). Rows are Settings-style icon tiles, each in its
/// own palette tint, so the card reads as part of the app, not as an ad.
///
/// Only what the free tier does not have is listed: every nutrient, barcode
/// scans beyond the free daily one (owner decision 2026-12-25), trends
/// beyond the last week with the weekly nutrient insights, history beyond 30
/// days (calendar and weight chart) and saved meals beyond the free few. The
/// food database, Apple Health, weight tracking, copying a day and iCloud
/// sync are free for everyone and must never appear here.
///
/// With an onboarding `PaywallContext` the first row names the user's key
/// nutrients ("Track Iron, Vitamin B12 and Magnesium").
struct PaywallFeatureList: View {
    var context: PaywallContext? = nil
    var metrics: PaywallMetrics = .airy
    /// The paywall was opened from a locked scan: its row comes first.
    var scannerFirst = false

    var body: some View {
        VStack(alignment: .leading, spacing: metrics.featureRowSpacing) {
            if scannerFirst { scannerRow }
            if let keyRow {
                PaywallFeatureRow(icon: "leaf.fill", tint: Theme.tileGreen, title: keyRow)
            }
            // The count comes from the catalog — same wording as the upsell
            // card in Goals & nutrients that leads here.
            PaywallFeatureRow(icon: "pills.fill", tint: Theme.tileTeal,
                              title: Text("Track all \(NutrientCatalog.all.count) nutrients"))
            if !scannerFirst { scannerRow }
            PaywallFeatureRow(icon: "chart.bar.fill", tint: Theme.tileBlue,
                              title: Text("Spot 90-day trends and nutrient gaps"))
            PaywallFeatureRow(icon: "calendar", tint: Theme.tileSand,
                              title: Text("See your full food and weight history"))
            PaywallFeatureRow(icon: "fork.knife", tint: Theme.tileCoral,
                              title: Text("Save as many meals as you like"))
        }
        .padding(.horizontal, metrics.featureCardInset)
        .padding(.vertical, metrics.featureCardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Theme.cornerRadius)
                .fill(Theme.card)
                .shadow(color: Theme.cardShadow, radius: 8, y: 2)
        )
    }

    private var scannerRow: some View {
        PaywallFeatureRow(icon: "barcode.viewfinder", tint: Theme.tileSlate,
                          title: Text("Unlimited barcode scanner"))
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

/// One benefit: tile + a single promise. A long translation wraps to a second
/// line and the row grows — the text is never shrunk or truncated.
private struct PaywallFeatureRow: View {
    let icon: String
    let tint: Color
    let title: Text

    var body: some View {
        HStack(spacing: 12) {
            // The tile is a fixed 28 pt: past this size its glyph would
            // outgrow it.
            SettingsRowIcon(systemName: icon, tint: tint)
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            title
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                // Not a trailing Spacer: its gap would cost the text 12 pt
                // and wrap lines that otherwise fit an iPhone SE.
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

#Preview {
    ZStack {
        AppBackground()
        PaywallFeatureList()
            .padding(20)
    }
}

#if DEBUG
#Preview("Personalised, dark") {
    ZStack {
        AppBackground()
        PaywallFeatureList(context: .sample)
            .padding(20)
    }
    .preferredColorScheme(.dark)
}
#endif
