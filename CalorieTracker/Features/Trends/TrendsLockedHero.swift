import SwiftUI

/// First card of a range that needs Premium: the user's real calories chart
/// for that range, blurred behind a lock, then what Premium adds and the one
/// unlock action. The whole card is the button (→ paywall), so the filled
/// "Unlock trends" bar is its label, not a second control.
struct TrendsLockedHero: View {
    let snapshot: TrendsSnapshot
    let onUnlock: () -> Void

    var body: some View {
        Button(action: onUnlock) {
            VStack(spacing: 16) {
                TrendsCardHeader(icon: "flame.fill", tint: TrendsTint.calories, title: "Calories") {
                    TrendsLockGlyph()
                }

                TrendsCaloriesChart(bars: snapshot.bars, range: snapshot.range,
                                    start: snapshot.chartStart, end: snapshot.period.endDate)
                    .frame(height: 136)
                    .blur(radius: 5)
                    .overlay {
                        Image(systemName: "lock.fill")
                            .font(.title3)
                            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                            .foregroundStyle(Theme.accent)
                            .frame(width: 50, height: 50)
                            .background(Theme.accentSoft, in: Circle())
                            .overlay(Circle().stroke(Theme.card, lineWidth: 3))
                    }
                    .id(snapshot.range)
                    .accessibilityHidden(true)

                VStack(spacing: 5) {
                    Text("Your last \(snapshot.range.days) days")
                        .font(.headline)
                        .foregroundStyle(Theme.textPrimary)
                    Text("See the bigger picture with Premium: calories, macros, weight and nutrients over \(TrendsRange.month.days) and \(TrendsRange.quarter.days) days.")
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)

                Text("Unlock trends")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .ctaFit()
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.radiusButton, style: .continuous)
                            .fill(Theme.accentStrong)
                    )
            }
            .trendsCardSurface()
        }
        .buttonStyle(.pressableCard)
        .accessibilityElement(children: .combine)
    }
}

/// Quiet upsell under the free 7-day view, styled like the nutrients upsell
/// on the Goals screen: says what Premium adds here and opens the paywall.
struct TrendsUpsellRow: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                SettingsRowIcon(systemName: "sparkles", tint: Theme.tileGreen)
                VStack(alignment: .leading, spacing: 2) {
                    Text("See \(TrendsRange.month.days) and \(TrendsRange.quarter.days) days")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(Theme.accentDeep)
                    Text("Long-term trends with Premium")
                        .font(.caption)
                        .foregroundStyle(Theme.accentLabel)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                Spacer(minLength: 12)
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.accentLabel)
            }
            .settingsIconRowPadding()
            .background(Theme.accentSoft,
                        in: RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressableCard)
        .accessibilityElement(children: .combine)
    }
}
