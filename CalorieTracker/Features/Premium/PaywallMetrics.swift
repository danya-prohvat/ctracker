import SwiftUI

/// Vertical rhythm of the paywall's first screen (headline, value list,
/// plans, main button). Release 1.1 grew the value list to five or six rows,
/// so the page comes in five densities and `PaywallView` shows the airiest
/// one that fits the screen without scrolling (`ViewThatFits`): a long
/// translation or a small phone gets a tighter page, never smaller text.
/// Text keeps its Dynamic Type size in all of them — only the hero icon,
/// paddings and gaps give way.
struct PaywallMetrics {
    /// The hero icon is the first thing to go when space runs out.
    var showsHero = true
    var heroSize: CGFloat = 60
    /// Space above the first element. Every paywall has an X in the top
    /// corner (owner decision 2026-12-25): without the hero the headline
    /// starts the page and has to clear that button.
    var top: CGFloat = 32
    var sectionSpacing: CGFloat = 20
    var featureRowSpacing: CGFloat = 12
    var featureCardPadding: CGFloat = 16
    var featureCardInset: CGFloat = 16
    var planRowPadding: CGFloat = 13
    var planSpacing: CGFloat = 10
    var ctaHeight: CGFloat = 54

    /// Regular iPhones in most languages, and iPad.
    static let airy = PaywallMetrics()

    /// Same page, closer together — a personalised fifth row or a long
    /// language on a 6.1-inch phone.
    static let snug = PaywallMetrics(
        heroSize: 48, top: 26, sectionSpacing: 16,
        featureRowSpacing: 9, featureCardPadding: 13, planRowPadding: 11
    )

    /// No hero icon — an iPhone SE in English, long languages elsewhere.
    static let compact = PaywallMetrics(
        showsHero: false, top: 54, sectionSpacing: 14,
        featureRowSpacing: 8, featureCardPadding: 12, featureCardInset: 14,
        planRowPadding: 10, planSpacing: 9, ctaHeight: 50
    )

    /// The tightest page that still reads well — keeps the main button on
    /// an iPhone SE when a long language wraps several rows.
    static let dense = PaywallMetrics(
        showsHero: false, top: 52, sectionSpacing: 11,
        featureRowSpacing: 6, featureCardPadding: 10, featureCardInset: 14,
        planRowPadding: 8, planSpacing: 8, ctaHeight: 48
    )

    /// Six rows (the personalised one on top) in a long language on an
    /// iPhone SE: gaps only, rows and the button keep their height. The gap
    /// between plans stays 8: the BEST VALUE badge rises 7 above its row.
    static let packed = PaywallMetrics(
        showsHero: false, top: 50, sectionSpacing: 8,
        featureRowSpacing: 3, featureCardPadding: 8, featureCardInset: 14,
        planRowPadding: 7, planSpacing: 8, ctaHeight: 48
    )
}
