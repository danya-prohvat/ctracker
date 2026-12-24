import SwiftUI

extension View {
    /// The onboarding CTA floating over the step: pinned through
    /// `safeAreaInset`, with NO bar or material behind it, so the scroll
    /// content passes under the button and can still scroll fully above it —
    /// the same pattern as `ProductFormCTABar` and `QuantityActionBar` (user
    /// decision 2026-12-21; the `.ultraThinMaterial` bar on "What matters to
    /// you?" and "Your plan" covered the list). Every onboarding step with a
    /// pinned CTA goes through this.
    func onboardingFloatingFooter<Footer: View>(@ViewBuilder _ footer: () -> Footer) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            // The VStack keeps the inset a real (zero-size) view when a step
            // has no footer (`EmptyView` on goal, activity, diet): with an
            // empty inset the scaffold's `minHeight` centering was lost and
            // those steps hugged the top (regression of 2026-12-21, fixed
            // 2026-12-24).
            VStack(spacing: 0) {
                footer()
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 12)
                    .contentColumn()
            }
        }
    }
}
