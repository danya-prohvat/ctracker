import SwiftUI

/// Fitting rules for text inside size-constrained controls, so long
/// localizations degrade gracefully instead of wrapping inside pills or
/// overflowing fixed-height CTAs.
extension View {
    /// Badge/capsule labels ("Try free", "BEST VALUE"): never wrap — the pill
    /// keeps one line and grows, neighboring flexible text wraps instead.
    func badgeFit() -> some View {
        self.lineLimit(1).fixedSize()
    }

    /// Fixed-height CTA and tab labels: stay on one line, shrinking slightly
    /// when a long localization (or large Dynamic Type) would otherwise wrap.
    /// The main onboarding / paywall buttons pass `minimumScale: 0.85,
    /// lines: 2` (user decision 2026-11-13): their text must stay big, so a
    /// long localization wraps to a second line instead of shrinking further.
    func ctaFit(minimumScale: CGFloat = 0.75, lines: Int = 1) -> some View {
        self.lineLimit(lines)
            .minimumScaleFactor(minimumScale)
            .multilineTextAlignment(.center)
    }
}
