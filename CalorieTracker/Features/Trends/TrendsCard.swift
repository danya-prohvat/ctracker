import SwiftUI

/// Card chrome shared by every Trends section: a soft icon tile and title
/// (the stat-card header of the Calendar tab), an optional trailing note,
/// then the section's content on the standard app card.
///
/// Inside a locked range (`\.trendsUnlock` set by `TrendsSections`) the
/// header stays readable while the content — the user's real numbers and
/// charts — is blurred, hidden from VoiceOver, and the whole card becomes
/// one button that opens the paywall.
struct TrendsCard<Trailing: View, Content: View>: View {
    let icon: String
    let tint: Color
    let title: LocalizedStringKey
    @ViewBuilder var trailing: () -> Trailing
    @ViewBuilder var content: () -> Content

    @Environment(\.trendsUnlock) private var unlock

    var body: some View {
        if let unlock {
            Button(action: unlock) { card(locked: true) }
                .buttonStyle(.pressableCard)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(title))
                .accessibilityValue("Locked, available with Premium")
                .accessibilityAddTraits(.isButton)
        } else {
            card(locked: false)
        }
    }

    private func card(locked: Bool) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            TrendsCardHeader(icon: icon, tint: tint, title: title) {
                if locked { TrendsLockGlyph() } else { trailing() }
            }
            content()
                .blur(radius: locked ? 9 : 0)
                .allowsHitTesting(!locked)
        }
        .trendsCardSurface()
    }
}

extension TrendsCard where Trailing == EmptyView {
    init(icon: String, tint: Color, title: LocalizedStringKey,
         @ViewBuilder content: @escaping () -> Content) {
        self.init(icon: icon, tint: tint, title: title, trailing: { EmptyView() }, content: content)
    }
}

/// Icon tile + title + trailing slot.
struct TrendsCardHeader<Trailing: View>: View {
    let icon: String
    let tint: Color
    let title: LocalizedStringKey
    @ViewBuilder var trailing: () -> Trailing

    /// The tile grows with the text size, so the glyph never outgrows it.
    @ScaledMetric(relativeTo: .footnote) private var tile: CGFloat = 26

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: icon)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: tile, height: tile)
                .background(tint.opacity(0.15),
                            in: RoundedRectangle(cornerRadius: tile * 0.3, style: .continuous))
                .accessibilityHidden(true)
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
            Spacer(minLength: 8)
            trailing()
        }
    }
}

/// Small lock in a locked card's header, where its note would be.
struct TrendsLockGlyph: View {
    var body: some View {
        Image(systemName: "lock.fill")
            .font(.footnote)
            .foregroundStyle(Theme.textTertiary)
            .accessibilityHidden(true)
    }
}

extension View {
    /// Padding and the standard card behind a Trends section. The clip
    /// keeps a locked card's blur inside its rounded edge.
    func trendsCardSurface() -> some View {
        self
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .clipShape(RoundedRectangle(cornerRadius: Theme.radiusCard, style: .continuous))
            .glassCard()
    }
}

/// Header accents — one hue per card, all from the app palette. Weight is
/// the accent green on purpose: the weight card on Today and the weight
/// screen this card opens draw their line in it.
enum TrendsTint {
    static let calories = Theme.accent
    static let macros = Theme.tileSand
    static let weight = Theme.accent
    static let nutrients = Theme.tileTeal
}

private struct TrendsUnlockKey: EnvironmentKey {
    static let defaultValue: (() -> Void)? = nil
}

extension EnvironmentValues {
    /// Non-nil while the picked range needs Premium: cards blur their
    /// content and call this (→ paywall) when tapped.
    var trendsUnlock: (() -> Void)? {
        get { self[TrendsUnlockKey.self] }
        set { self[TrendsUnlockKey.self] = newValue }
    }
}
