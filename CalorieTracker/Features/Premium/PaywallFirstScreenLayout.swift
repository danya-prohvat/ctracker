import SwiftUI

/// Hands its single child a fixed height *proposal* and takes whatever size
/// the child answers with. A scroll view proposes no height at all, so
/// `ViewThatFits` inside one would always pick its first candidate; wrapped
/// in this layout it compares the candidates against the visible height of
/// the paywall instead, while the chosen page still sizes itself.
struct PaywallFirstScreenLayout: Layout {
    /// Height the first screen may take without scrolling.
    let height: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews.first?.sizeThatFits(childProposal(width: proposal.width)) ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize,
                       subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: childProposal(width: bounds.width))
    }

    private func childProposal(width: CGFloat?) -> ProposedViewSize {
        ProposedViewSize(width: width, height: height)
    }
}
